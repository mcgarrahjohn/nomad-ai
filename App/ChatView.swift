import SwiftUI
import UIKit
import PDFKit
import PhotosUI
import UniformTypeIdentifiers

extension Notification.Name {
    static let editDraft = Notification.Name("editDraft")
}

struct ChatView: View {
    @EnvironmentObject var chatStore: ChatStore
    @EnvironmentObject var modelStore: ModelStore
    @State private var input = ""
    @State private var showConversations = false
    @State private var showTune = false
    @State private var showDocPicker = false
    @State private var showPhotoPicker = false
    @State private var showCamera = false
    @State private var photoSelection: PhotosPickerItem?
    @State private var pendingDoc: (name: String, text: String)?
    @State private var pendingImage: Data?
    @State private var attachNotice: String?
    @StateObject private var recorder = VoiceRecorder()
    @ObservedObject private var network = NetworkMonitor.shared
    @FocusState private var inputFocused: Bool

    var body: some View {
        NavigationStack {
            Group {
                // Tapping anywhere above the input bar puts the keyboard away.
                // simultaneousGesture so message long-press menus still work.
                if chatStore.currentMessages.isEmpty {
                    emptyState
                } else {
                    messageList
                }
            }
            .contentShape(Rectangle())
            .simultaneousGesture(TapGesture().onEnded { inputFocused = false })
            // The composer rides on the scroll view's bottom safe area rather
            // than sitting beside it in a VStack. That is the layout iOS is
            // built for: the keyboard inset lands on the scroll view, the
            // composer is carried up with it, and the content keeps its place
            // relative to the bottom on its own.
            //
            // As siblings in a VStack the keyboard shrank both, nothing held
            // the thread's end, and every attempt to chase the offset by hand
            // fixed one direction while breaking the other — ending with a
            // keyboard-sized hole under the last message.
            .safeAreaInset(edge: .bottom, spacing: 0) {
                VStack(spacing: 0) {
                    if chatStore.isLoadingModel {
                        HStack(spacing: 8) {
                            ProgressView()
                            Text("Loading \(chatStore.loadingModelName ?? modelStore.activeModel?.name ?? "model")…")
                                .font(.footnote)
                                .foregroundStyle(Nomad.slate)
                        }
                        .padding(.vertical, 6)
                    }
                    // Say plainly that the phone is offline — the model otherwise
                    // sounds permanently incapable ("I cannot access websites")
                    // when all that's needed is turning a connection back on.
                    if !network.isOnline {
                        HStack(spacing: 6) {
                            Image(systemName: "wifi.slash")
                                .font(.system(size: 11))
                            Text("Offline — everything still works except web search")
                                .font(.system(size: 12))
                        }
                        .foregroundStyle(Nomad.faint)
                        .padding(.vertical, 6)
                    }
                    inputBar
                }
                .background(Nomad.canvas)
            }
            .background(Nomad.canvas)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .principal) { modelSwitcher }
                ToolbarItem(placement: .topBarLeading) {
                    Button { showConversations = true } label: {
                        Image(systemName: "sidebar.left")
                    }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button { chatStore.newChat() } label: {
                        Image(systemName: "square.and.pencil")
                    }
                }
            }
            .tint(Nomad.ember)
            .sheet(isPresented: $showConversations) { ConversationListView() }
            .sheet(isPresented: $showTune) {
                ChatTuneSheet(model: modelStore.activeModel)
                    .presentationDetents([.medium])
                    .presentationCornerRadius(Nomad.sheetRadius)
            }
            .fileImporter(isPresented: $showDocPicker,
                          allowedContentTypes: [.pdf, .plainText, UTType("net.daringfireball.markdown") ?? .plainText],
                          allowsMultipleSelection: false) { result in
                if case .success(let urls) = result, let url = urls.first {
                    attachDocument(url)
                }
            }
            .photosPicker(isPresented: $showPhotoPicker, selection: $photoSelection, matching: .images)
            .onChange(of: photoSelection) {
                guard let item = photoSelection else { return }
                photoSelection = nil
                Task {
                    if let data = try? await item.loadTransferable(type: Data.self) {
                        attachImage(data)
                    }
                }
            }
            .sheet(isPresented: $showCamera) {
                CameraPicker { data in attachImage(data) }
                    .ignoresSafeArea()
            }
            .onReceive(NotificationCenter.default.publisher(for: .editDraft)) { note in
                if let text = note.object as? String {
                    input = text
                    inputFocused = true
                }
            }
            #if DEBUG
            // `--keyboard-cycle` raises the keyboard, then drops it, so the
            // whole animation can be recorded and stepped through frame by
            // frame. Keyboard timing bugs are invisible in a screenshot.
            .onAppear {
                guard ProcessInfo.processInfo.arguments.contains("--keyboard-cycle") else { return }
                DispatchQueue.main.asyncAfter(deadline: .now() + 2) { inputFocused = true }
                DispatchQueue.main.asyncAfter(deadline: .now() + 5) { inputFocused = false }
            }
            #endif
        }
    }

    /// Tap the title to switch between downloaded models without leaving the chat.
    private var modelSwitcher: some View {
        Menu {
            ForEach(ModelCatalog.models.filter { $0.kind == .chat && modelStore.states[$0.id] == .downloaded }) { model in
                Button {
                    modelStore.activeModelID = model.id
                } label: {
                    if modelStore.activeModelID == model.id {
                        Label(model.name, systemImage: "checkmark")
                    } else {
                        Text(model.name)
                    }
                }
            }
        } label: {
            HStack(spacing: 4) {
                Text(modelStore.activeModel?.name ?? "Nomad AI")
                    .font(.system(size: 17, weight: .semibold))
                if modelStore.activeModel != nil {
                    Image(systemName: "chevron.down")
                        .font(.caption2.weight(.bold))
                        .foregroundStyle(Nomad.faint)
                }
            }
            .foregroundStyle(Nomad.ink)
        }
        .disabled(chatStore.isGenerating)
    }

    private var emptyState: some View {
        VStack(spacing: 12) {
            Spacer()
            ZStack {
                Circle()
                    .fill(Nomad.ember.opacity(0.1))
                    .frame(width: 92, height: 92)
                Image(systemName: "antenna.radiowaves.left.and.right.slash")
                    .font(.system(size: 40))
                    .foregroundStyle(Nomad.ember)
            }
            .padding(.bottom, 6)
            Text("Off grid. On point.")
                .font(Nomad.headline(22))
                .foregroundStyle(Nomad.ink)
            Text(modelStore.activeModel == nil
                 ? "Download a model in the Models tab — then this phone answers on its own, anywhere."
                 : "\(modelStore.activeModel!.name) is standing by. No signal needed.")
                .font(.system(size: 15))
                .foregroundStyle(Nomad.slate)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 36)
            if modelStore.activeModel != nil {
                VStack(spacing: 8) {
                    ForEach(starterPrompts, id: \.self) { prompt in
                        Button {
                            chatStore.send(prompt, modelStore: modelStore)
                        } label: {
                            Text(prompt)
                                .font(.system(size: 14))
                                .foregroundStyle(Nomad.ink)
                                .padding(.horizontal, 14)
                                .padding(.vertical, 9)
                                .background(Nomad.card, in: Capsule())
                                .overlay(Capsule().strokeBorder(Nomad.hairline))
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.top, 14)
            }
            Spacer()
        }
        .frame(maxWidth: .infinity)
    }

    private let starterPrompts = [
        "How do I purify water in the field?",
        "Walk me through treating a deep cut",
        "Teach me to navigate without GPS",
    ]

    private var messageList: some View {
        ScrollViewReader { proxy in
            ScrollView {
                LazyVStack(spacing: 18) {
                    ForEach(chatStore.currentMessages) { message in
                        MessageBubble(message: message,
                                      isLast: message.id == chatStore.currentMessages.last?.id)
                            .id(message.id)
                    }
                }
                .padding(.horizontal, 16)
                .padding(.top, 12)
                // Breathing room under the last bubble. At 8 the reply card
                // sat flush against the composer once the keyboard was up.
                .padding(.bottom, 12)
            }
            .scrollDismissesKeyboard(.immediately)
            // Opening a conversation puts you at the end of it, not the start.
            .onAppear { scrollToEnd(proxy) }
            .onChange(of: chatStore.currentMessages.last?.text) { scrollToEnd(proxy) }
            .onChange(of: chatStore.currentID) { scrollToEnd(proxy) }
            .onChange(of: inputFocused) { _, focused in
                if focused { scrollToEnd(proxy) }
            }
            // A correction AFTER the keyboard has finished leaving, not during.
            //
            // The safe-area layout settles this by itself in the simulator,
            // on both a short thread and a forty-message one — but not on the
            // device, where the content was reported staying up. Rather than
            // guess at why, this re-pins the end of the thread once the
            // keyboard is fully gone: a no-op when the layout already did the
            // right thing, and instant rather than animated, so it cannot
            // read as the content lagging behind the keyboard.
            .onReceive(NotificationCenter.default.publisher(
                for: UIResponder.keyboardDidHideNotification)) { _ in
                guard let last = chatStore.currentMessages.last else { return }
                proxy.scrollTo(last.id, anchor: .bottom)
            }
        }
    }

    private func scrollToEnd(_ proxy: ScrollViewProxy) {
        #if DEBUG
        // `--chat-top` parks the thread at the first message instead. A chat
        // opens at the newest message, which is right for reading and wrong
        // for a screenshot: a long answer pushes the question that prompted
        // it off the top, so the picture shows a reply to nothing.
        if ProcessInfo.processInfo.arguments.contains("--chat-top"),
           let first = chatStore.currentMessages.first {
            DispatchQueue.main.async { proxy.scrollTo(first.id, anchor: .top) }
            return
        }
        #endif
        guard let last = chatStore.currentMessages.last else { return }
        DispatchQueue.main.async {
            withAnimation(.easeOut(duration: 0.25)) {
                proxy.scrollTo(last.id, anchor: .bottom)
            }
        }
    }

    // MARK: Input

    private var inputBar: some View {
        VStack(spacing: 6) {
            if let imageData = pendingImage, let thumb = UIImage(data: imageData) {
                HStack(spacing: 8) {
                    Image(uiImage: thumb)
                        .resizable()
                        .aspectRatio(contentMode: .fill)
                        .frame(width: 44, height: 44)
                        .clipShape(RoundedRectangle(cornerRadius: 8))
                    Text("Photo attached")
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(Nomad.ink)
                    Button {
                        pendingImage = nil
                    } label: {
                        Image(systemName: "xmark.circle.fill")
                            .font(.system(size: 14))
                            .foregroundStyle(Nomad.faint)
                    }
                }
                .padding(.horizontal, 12).padding(.vertical, 6)
                .background(Nomad.well, in: RoundedRectangle(cornerRadius: 12))
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, 16)
            }
            if let doc = pendingDoc {
                HStack(spacing: 6) {
                    Image(systemName: "doc.text.fill")
                        .font(.system(size: 12))
                        .foregroundStyle(Nomad.glacial)
                    Text(doc.name)
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(Nomad.ink)
                        .lineLimit(1)
                    Button {
                        pendingDoc = nil
                    } label: {
                        Image(systemName: "xmark.circle.fill")
                            .font(.system(size: 14))
                            .foregroundStyle(Nomad.faint)
                    }
                }
                .padding(.horizontal, 12).padding(.vertical, 7)
                .background(Nomad.well, in: Capsule())
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, 16)
            }
            if let notice = attachNotice {
                Text(notice)
                    .font(.system(size: 12))
                    .foregroundStyle(Nomad.faint)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, 20)
            }
            HStack(spacing: 10) {
                attachMenu
                TextField("Ask anything — no signal needed", text: $input, axis: .vertical)
                    .lineLimit(1...5)
                    .font(Nomad.bodyMD)
                    .focused($inputFocused)
                micButton
                Button { showTune = true } label: {
                    Image(systemName: "slider.horizontal.3")
                        .font(.system(size: 17, weight: .medium))
                        .foregroundStyle(Nomad.faint)
                }
                sendButton
            }
            .padding(.leading, 12)
            .padding(.trailing, 6)
            .padding(.vertical, 6)
            // The design's keyline, not the near-invisible hairline: it is
            // what makes this read as a field you type into rather than as a
            // card that happens to be at the bottom.
            .background(Nomad.card, in: Capsule())
            .overlay(Capsule().strokeBorder(Nomad.keyline, lineWidth: 1))
            .shadow(color: Color.black.opacity(0.05), radius: 2, x: 0, y: 1)
            .padding(.horizontal, 12)
            // Space ABOVE the capsule as well as below. Without it the
            // composer's edge sat on the scroll view's inset boundary, so the
            // last reply card appeared to rest on top of it.
            .padding(.top, 10)
            // And below, so it clears the tab bar instead of resting on it.
            // This is the gap to adjust for composer-to-tab-bar spacing: the
            // tab bar's own top padding grows the bar UPWARDS, which closes
            // this gap rather than opening it.
            //
            // 16 here + 6 of tab-bar top padding = 22 below the capsule, to
            // match 12 of content padding + 10 of capsule top padding above
            // it. Measured rather than eyeballed, because the tab pill has
            // its own fill and makes the lower gap read larger than it is.
            .padding(.bottom, 16)
        }
    }

    private var attachMenu: some View {
        Menu {
            Button {
                if UIImagePickerController.isSourceTypeAvailable(.camera) {
                    showCamera = true
                } else {
                    notice("No camera on this device.")
                }
            } label: {
                Label("Take Photo", systemImage: "camera")
            }
            Button {
                showPhotoPicker = true
            } label: {
                Label("Choose Photo", systemImage: "photo")
            }
            Button {
                showDocPicker = true
            } label: {
                Label("Attach Document", systemImage: "doc.text")
            }
        } label: {
            Image(systemName: "plus.circle.fill")
                .font(.system(size: 24))
                .foregroundStyle(Nomad.faint)
        }
    }

    private func notice(_ text: String) {
        attachNotice = text
        DispatchQueue.main.asyncAfter(deadline: .now() + 3) {
            if attachNotice == text { attachNotice = nil }
        }
    }

    private func attachImage(_ data: Data) {
        // Re-encode as JPEG at a sane size for the vision model.
        guard let image = UIImage(data: data) else {
            notice("Couldn't read that photo.")
            return
        }
        let maxSide: CGFloat = 1280
        let scale = min(1, maxSide / max(image.size.width, image.size.height))
        let size = CGSize(width: image.size.width * scale, height: image.size.height * scale)
        let renderer = UIGraphicsImageRenderer(size: size)
        let resized = renderer.image { _ in image.draw(in: CGRect(origin: .zero, size: size)) }
        guard let jpeg = resized.jpegData(compressionQuality: 0.85) else {
            notice("Couldn't read that photo.")
            return
        }
        pendingImage = jpeg
        if modelStore.states[ModelCatalog.smolVLM.id] != .downloaded {
            notice("Download \(ModelCatalog.smolVLM.name) in Models → Photos so the AI can see it.")
        }
    }

    /// Voice typing: tap to record, tap again to transcribe into the input field.
    @ViewBuilder
    private var micButton: some View {
        if recorder.isTranscribing {
            ProgressView()
                .controlSize(.small)
        } else {
            Button {
                micTapped()
            } label: {
                Image(systemName: recorder.isRecording ? "stop.circle.fill" : "mic")
                    .font(.system(size: recorder.isRecording ? 22 : 17, weight: .medium))
                    .foregroundStyle(recorder.isRecording ? Nomad.ember : Nomad.faint)
                    .symbolEffect(.pulse, isActive: recorder.isRecording)
            }
        }
    }

    private func micTapped() {
        if recorder.isRecording {
            let samples = recorder.stop()
            guard let model = bestSpeechModel else { return }
            recorder.isTranscribing = true
            let path = modelStore.localURL(for: model).path
            Task {
                defer { recorder.isTranscribing = false }
                do {
                    try await WhisperCore.shared.ensureLoaded(path: path)
                    let text = try await WhisperCore.shared.transcribe(samples: samples)
                    if !text.isEmpty {
                        input = input.isEmpty ? text : input + " " + text
                    } else {
                        notice("Didn't catch anything — try again a little louder.")
                    }
                } catch {
                    notice("Voice typing failed: \(error.localizedDescription)")
                }
            }
            return
        }
        guard bestSpeechModel != nil else {
            notice("Download a voice model in Models → Voice Typing first.")
            return
        }
        Task {
            guard await recorder.requestPermission() else {
                notice("Microphone access is off — enable it in iOS Settings.")
                return
            }
            do {
                try recorder.start()
            } catch {
                notice("Couldn't start the microphone: \(error.localizedDescription)")
            }
        }
    }

    /// Highest-tier downloaded voice model (Small > Base > Tiny).
    private var bestSpeechModel: CatalogModel? {
        ModelCatalog.speechPlan.reversed()
            .map(\.model)
            .first { modelStore.states[$0.id] == .downloaded }
    }

    @ViewBuilder
    private var sendButton: some View {
        if chatStore.isGenerating {
            Button { chatStore.stop() } label: {
                Image(systemName: "stop.fill")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(.white)
                    .frame(width: 36, height: 36)
                    .background(Nomad.ember, in: Circle())
            }
        } else {
            Button {
                sendNow()
            } label: {
                // The design's send button: a solid ember disc with a plain
                // white arrow, not a tinted SF Symbol. It is the brightest
                // thing on the screen, which is the point.
                Image(systemName: "arrow.up")
                    .font(.system(size: 17, weight: .semibold))
                    .foregroundStyle(.white)
                    .frame(width: 36, height: 36)
                    .background(canSend ? Nomad.ember : Nomad.faint.opacity(0.4), in: Circle())
            }
            .disabled(!canSend)
        }
    }

    private var canSend: Bool {
        !input.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            || pendingDoc != nil || pendingImage != nil
    }

    private func sendNow() {
        let text = input.trimmingCharacters(in: .whitespacesAndNewlines)
        let doc = pendingDoc
        let image = pendingImage
        input = ""
        pendingDoc = nil
        pendingImage = nil

        if let image {
            let message = text.isEmpty ? "What's in this photo?" : text
            let dir = ChatStore.chatsDirectory.deletingLastPathComponent()
                .appendingPathComponent("Attachments", isDirectory: true)
            try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
            let file = dir.appendingPathComponent("\(UUID().uuidString).jpg")
            try? image.write(to: file)
            chatStore.send(message, imagePath: file.path, modelStore: modelStore)
            return
        }

        guard let doc else {
            chatStore.send(text, modelStore: modelStore)
            return
        }
        let question = text.isEmpty ? "Summarize this document." : text
        Task {
            let context = await documentContext(question: question, doc: doc)
            chatStore.send(question,
                           attachmentName: doc.name,
                           hiddenContext: context,
                           modelStore: modelStore)
        }
    }

    /// What the model gets to see from an attached document. With a documents
    /// model downloaded, the whole file is searched on-device for the parts
    /// that answer the question; otherwise the first pages go in directly.
    private func documentContext(question: String, doc: (name: String, text: String)) async -> String {
        let searcher = ModelCatalog.documentPlan.reversed()
            .map(\.model)
            .first { modelStore.states[$0.id] == .downloaded }
        if doc.text.count > 6000, let searcher {
            let path = modelStore.localURL(for: searcher).path
            if let parts = try? await DocumentSearch.topChunks(question: question, document: doc.text,
                                                              modelPath: path, k: 4) {
                return "Relevant parts of the attached document “\(doc.name)”:\n\n"
                    + parts.joined(separator: "\n[…]\n")
            }
        }
        var body = doc.text
        if body.count > 8000 {
            body = String(body.prefix(8000)) + "\n[…document truncated]"
        }
        return "Attached document “\(doc.name)”:\n\n\(body)"
    }

    private func attachDocument(_ url: URL) {
        let secured = url.startAccessingSecurityScopedResource()
        defer { if secured { url.stopAccessingSecurityScopedResource() } }
        var text: String?
        if url.pathExtension.lowercased() == "pdf" {
            if let pdf = PDFDocument(url: url) {
                text = (0..<pdf.pageCount).compactMap { pdf.page(at: $0)?.string }.joined(separator: "\n")
            }
        } else {
            text = try? String(contentsOf: url, encoding: .utf8)
        }
        guard let extracted = text?.trimmingCharacters(in: .whitespacesAndNewlines), !extracted.isEmpty else {
            attachNotice = "Couldn't read any text from that file."
            DispatchQueue.main.asyncAfter(deadline: .now() + 3) { attachNotice = nil }
            return
        }
        pendingDoc = (url.lastPathComponent, extracted)
    }
}

// MARK: - Messages

struct MessageBubble: View {
    @EnvironmentObject var chatStore: ChatStore
    @EnvironmentObject var modelStore: ModelStore
    let message: ChatMessage
    var isLast = false

    var body: some View {
        switch message.role {
        case .user: userBubble
        case .assistant: assistantBlock
        case .system: systemNotice
        case .tool:
            // A tool that found nothing leaves no trace on screen. It stays in
            // the history for the model, but the chip would be a claim that a
            // source was used.
            if message.toolFoundNothing == true {
                EmptyView()
            } else {
                toolChip
            }
        }
    }

    /// A quiet capsule marking that a tool ran ("Web Search · oslo weather").
    private var toolChip: some View {
        HStack(spacing: 6) {
            Image(systemName: "wrench.and.screwdriver")
                .font(.system(size: 11))
            Text(message.text)
                .font(Nomad.body(13, weight: .medium))
                .lineLimit(1)
            if message.hiddenContext == nil {
                ProgressView().controlSize(.mini)
            }
        }
        .foregroundStyle(Nomad.slate)
        .padding(.horizontal, 12).padding(.vertical, 7)
        .background(Nomad.tile, in: Capsule())
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var userBubble: some View {
        VStack(alignment: .trailing, spacing: 4) {
            if let path = message.imagePath, let thumb = UIImage(contentsOfFile: path) {
                Image(uiImage: thumb)
                    .resizable()
                    .aspectRatio(contentMode: .fill)
                    .frame(maxWidth: 220, maxHeight: 220)
                    .clipShape(RoundedRectangle(cornerRadius: 14))
            }
            if let name = message.attachmentName {
                HStack(spacing: 5) {
                    Image(systemName: "doc.text.fill").font(.system(size: 11))
                    Text(name).font(.system(size: 12, weight: .medium)).lineLimit(1)
                }
                .padding(.horizontal, 10).padding(.vertical, 5)
                .background(Nomad.well, in: Capsule())
                .foregroundStyle(Nomad.slate)
            }
            HStack {
                Spacer(minLength: 48)
                Text(message.text)
                    // Same size as the reply below it — a thread in two
                    // different sizes reads as two kinds of text.
                    .font(Nomad.bodyMessage)
                    .foregroundStyle(.white)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 11)
                    // Square-ish on the corner nearest the sender, as the
                    // design draws it — the one detail that makes a pair of
                    // bubbles read as a conversation rather than two pills.
                    .background(Nomad.ember, in: UnevenRoundedRectangle(
                        topLeadingRadius: 16, bottomLeadingRadius: 16,
                        bottomTrailingRadius: 16, topTrailingRadius: 5,
                        style: .continuous))
                    .contextMenu { copyButton; editButton }
            }
        }
        .frame(maxWidth: .infinity, alignment: .trailing)
    }

    /// Assistant replies sit in a white card, the way the design has them: on
    /// the bare canvas a long answer ran into the next question with nothing
    /// to separate them, and the card is what makes the reply a thing you can
    /// scroll back to.
    private var assistantBlock: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 6) {
                Image(systemName: "location.north.circle.fill")
                    .font(.system(size: 13))
                    .symbolRenderingMode(.palette)
                    .foregroundStyle(.white, Nomad.ember)
                Text("NOMAD AI")
                    .font(Nomad.labelSM)
                    .tracking(Nomad.labelSMTracking)
                    .foregroundStyle(Nomad.slate)
            }
            // A generated picture leads the reply.
            if let path = message.imagePath, let picture = UIImage(contentsOfFile: path) {
                Image(uiImage: picture)
                    .resizable()
                    .aspectRatio(contentMode: .fit)
                    .frame(maxWidth: 300)
                    .clipShape(RoundedRectangle(cornerRadius: 14))
                    .contextMenu {
                        Button {
                            UIImageWriteToSavedPhotosAlbum(picture, nil, nil, nil)
                        } label: {
                            Label("Save to Photos", systemImage: "square.and.arrow.down")
                        }
                        ShareLink(item: Image(uiImage: picture), preview: SharePreview(message.text)) {
                            Label("Share", systemImage: "square.and.arrow.up")
                        }
                    }
            }
            let raw = ThinkingParser.split(message.text)
            let parts = (thinking: raw.thinking,
                         answer: ToolRunner.stripCalls(raw.answer),
                         isThinkingLive: raw.isThinkingLive)
            if let thinking = parts.thinking, !thinking.isEmpty {
                ThinkingDisclosure(text: thinking, isLive: parts.isThinkingLive)
            }
            if !parts.answer.isEmpty {
                MarkdownText(text: parts.answer)
                    .font(message.imagePath == nil ? Nomad.bodyMessage : Nomad.bodySM)
                    .foregroundStyle(message.imagePath == nil ? Nomad.ink : Nomad.slate)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .contextMenu { copyButton; regenerateButton }
            } else if parts.thinking == nil, message.imagePath == nil {
                Text("…").foregroundStyle(Nomad.faint)
            }
            if let stats = message.stats {
                NomadDivider()
                Text(stats)
                    .font(Nomad.labelSM)
                    .tracking(Nomad.labelSMTracking)
                    .foregroundStyle(Nomad.faint)
            }
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        // Same square-ish corner as the user bubble, mirrored to this side.
        .background(Nomad.card, in: UnevenRoundedRectangle(
            topLeadingRadius: 5, bottomLeadingRadius: 16,
            bottomTrailingRadius: 16, topTrailingRadius: 16,
            style: .continuous))
        .overlay {
            UnevenRoundedRectangle(topLeadingRadius: 5, bottomLeadingRadius: 16,
                                   bottomTrailingRadius: 16, topTrailingRadius: 16,
                                   style: .continuous)
                .strokeBorder(Nomad.keyline.opacity(0.6), lineWidth: 1)
        }
        .shadow(color: Color.black.opacity(0.05), radius: 2, x: 0, y: 1)
    }

    private var systemNotice: some View {
        Text(message.text)
            .font(Nomad.bodySM)
            .foregroundStyle(Nomad.slate)
            .padding(.horizontal, 12).padding(.vertical, 8)
            .background(Nomad.tile, in: RoundedRectangle(cornerRadius: Nomad.chipRadius))
            .frame(maxWidth: .infinity)
    }

    @ViewBuilder private var copyButton: some View {
        Button {
            UIPasteboard.general.string = ThinkingParser.split(message.text).answer
        } label: {
            Label("Copy", systemImage: "doc.on.doc")
        }
    }

    @ViewBuilder private var regenerateButton: some View {
        if message.role == .assistant, isLast, !chatStore.isGenerating {
            Button {
                chatStore.regenerate(modelStore: modelStore)
            } label: {
                Label("Regenerate", systemImage: "arrow.clockwise")
            }
        }
    }

    @ViewBuilder private var editButton: some View {
        if message.role == .user, !chatStore.isGenerating {
            Button {
                if let text = chatStore.editLastUserMessage() {
                    NotificationCenter.default.post(name: .editDraft, object: text)
                }
            } label: {
                Label("Edit & Resend", systemImage: "pencil")
            }
        }
    }
}

/// The system camera, returning a captured photo as JPEG data.
struct CameraPicker: UIViewControllerRepresentable {
    let onCapture: (Data) -> Void
    @Environment(\.dismiss) private var dismiss

    func makeUIViewController(context: Context) -> UIImagePickerController {
        let picker = UIImagePickerController()
        picker.sourceType = .camera
        picker.delegate = context.coordinator
        return picker
    }

    func updateUIViewController(_ controller: UIImagePickerController, context: Context) {}

    func makeCoordinator() -> Coordinator { Coordinator(self) }

    final class Coordinator: NSObject, UIImagePickerControllerDelegate, UINavigationControllerDelegate {
        let parent: CameraPicker
        init(_ parent: CameraPicker) { self.parent = parent }

        func imagePickerController(_ picker: UIImagePickerController,
                                   didFinishPickingMediaWithInfo info: [UIImagePickerController.InfoKey: Any]) {
            if let image = info[.originalImage] as? UIImage,
               let data = image.jpegData(compressionQuality: 0.9) {
                parent.onCapture(data)
            }
            parent.dismiss()
        }

        func imagePickerControllerDidCancel(_ picker: UIImagePickerController) {
            parent.dismiss()
        }
    }
}

/// Splits a reply into its hidden reasoning and the visible answer.
/// Handles the live-streaming case where `</think>` hasn't arrived yet.
enum ThinkingParser {
    static func split(_ text: String) -> (thinking: String?, answer: String, isThinkingLive: Bool) {
        guard let start = text.range(of: "<think>") else {
            return (nil, text, false)
        }
        if let end = text.range(of: "</think>") {
            let thinking = String(text[start.upperBound..<end.lowerBound])
                .trimmingCharacters(in: .whitespacesAndNewlines)
            let answer = String(text[end.upperBound...])
                .trimmingCharacters(in: .whitespacesAndNewlines)
            return (thinking.isEmpty ? nil : thinking, answer, false)
        }
        // Still thinking — everything after <think> is live reasoning.
        //
        // Nothing yet means SHOW NOTHING, not a placeholder. Qwen3 emits an
        // empty `<think></think>` pair even when thinking is switched off with
        // /no_think, and the old "…" stand-in turned that into a "Thinking…"
        // panel that appeared for about a tenth of a second and vanished — the
        // flicker visible before every answer, in both airplane mode and
        // online. Real reasoning still opens the panel the moment its first
        // token lands, which on these models is immediate.
        let thinking = String(text[start.upperBound...])
            .trimmingCharacters(in: .whitespacesAndNewlines)
        return (thinking.isEmpty ? nil : thinking, "", true)
    }
}

struct ThinkingDisclosure: View {
    let text: String
    let isLive: Bool
    @State private var expanded = false

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Button {
                withAnimation(.easeOut(duration: 0.2)) { expanded.toggle() }
            } label: {
                HStack(spacing: 6) {
                    Image(systemName: "lightbulb")
                        .font(.system(size: 11))
                    Text(isLive ? "Thinking…" : "Thought it through")
                        .font(.system(size: 13, weight: .medium))
                    Image(systemName: expanded ? "chevron.up" : "chevron.down")
                        .font(.system(size: 9, weight: .bold))
                }
                .foregroundStyle(Nomad.faint)
            }
            .buttonStyle(.plain)
            if expanded || isLive {
                Text(text)
                    .font(.system(size: 13))
                    .foregroundStyle(Nomad.slate)
                    .padding(10)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(Nomad.well, in: RoundedRectangle(cornerRadius: 10))
            }
        }
    }
}

/// Lightweight markdown rendering: fenced code blocks get a monospaced box,
/// everything else gets inline markdown (bold, italics, inline code).
struct MarkdownText: View {
    let text: String

    private struct Segment: Identifiable {
        let id: Int
        let text: String
        let isCode: Bool
    }

    private var segments: [Segment] {
        var result: [Segment] = []
        let parts = text.components(separatedBy: "```")
        for (i, part) in parts.enumerated() {
            var content = part
            let isCode = i % 2 == 1
            if isCode {
                if let newline = content.firstIndex(of: "\n"),
                   content[content.startIndex..<newline].count <= 20 {
                    content = String(content[content.index(after: newline)...])
                }
            }
            content = content.trimmingCharacters(in: .whitespacesAndNewlines)
            if !content.isEmpty {
                result.append(Segment(id: i, text: content, isCode: isCode))
            }
        }
        return result
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            ForEach(segments) { segment in
                if segment.isCode {
                    ScrollView(.horizontal, showsIndicators: false) {
                        Text(segment.text)
                            .font(.system(.footnote, design: .monospaced))
                    }
                    .padding(10)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(Nomad.well, in: RoundedRectangle(cornerRadius: 10))
                } else {
                    Text(inlineMarkdown(segment.text))
                        .lineSpacing(3)
                }
            }
        }
    }

    private func inlineMarkdown(_ string: String) -> AttributedString {
        var attributed = (try? AttributedString(
            markdown: string,
            options: .init(interpretedSyntax: .inlineOnlyPreservingWhitespace)))
            ?? AttributedString(string)

        // Markdown handles [Title](url); a bare URL needs detecting so source
        // lists are tappable however the model chose to write them.
        if let detector = try? NSDataDetector(types: NSTextCheckingResult.CheckingType.link.rawValue) {
            let plain = String(attributed.characters)
            let matches = detector.matches(in: plain, range: NSRange(plain.startIndex..., in: plain))
            for match in matches {
                guard let url = match.url,
                      let range = Range(match.range, in: plain),
                      let lower = AttributedString.Index(range.lowerBound, within: attributed),
                      let upper = AttributedString.Index(range.upperBound, within: attributed)
                else { continue }
                if attributed[lower..<upper].link == nil {
                    attributed[lower..<upper].link = url
                }
            }
        }
        return attributed
    }
}

// MARK: - In-chat tune sheet

/// The quick controls behind the sliders icon: thinking, reply length, creativity.
struct ChatTuneSheet: View {
    let model: CatalogModel?
    // Off by default. Thinking makes the model reason step by step before
    // answering, and on these tier sizes that reasoning is long — it fills the
    // screen with the model talking to itself before anything useful appears.
    // Someone who wants to watch it can turn it on; the default shouldn't be
    // the slowest, noisiest version of a first answer.
    @AppStorage("thinkingEnabled") private var thinkingEnabled = false
    @AppStorage("imagesMode") private var imagesMode = "auto"
    @AppStorage("maxTokens") private var maxTokens = 0
    @AppStorage("temperature") private var temperature = GenerationConfig.defaultTemperature
    @AppStorage("toolsRevision") private var toolsRevision = 0   // bumps when a tool is toggled
    @Environment(\.dismiss) private var dismiss

    private var toolsSummary: String {
        _ = toolsRevision
        let n = NomadTool.activeCount
        return n == 0 ? "Off" : "\(n)"
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    if model?.supportsThinking == true {
                        Toggle(isOn: $thinkingEnabled) {
                            Label("Thinking", systemImage: "lightbulb")
                        }
                        .tint(Nomad.ember)
                    }
                    NavigationLink {
                        ToolsListView()
                    } label: {
                        HStack {
                            Label("Tools", systemImage: "wrench.and.screwdriver")
                            Spacer()
                            Text(model?.supportsTools == false ? "Unavailable" : toolsSummary)
                                .foregroundStyle(.secondary)
                        }
                    }
                    .disabled(model?.supportsTools == false)
                    Picker(selection: $imagesMode) {
                        Text("Auto").tag("auto")
                        Text("On").tag("on")
                        Text("Off").tag("off")
                    } label: {
                        Label("Images", systemImage: "photo")
                    }
                    .pickerStyle(.menu)
                    .tint(Nomad.ember)
                } footer: {
                    if model?.supportsTools == false {
                        Text("\(model?.name ?? "This model") can't use tools reliably — switch to a Qwen3 model (Balanced or Best) to use them.")
                    } else if model?.supportsThinking == true {
                        Text("Thinking: \(model?.name ?? "the model") reasons step by step first — smarter but slower.")
                    }
                }
                Section("Reply length") {
                    NomadSegmented(options: [(value: 0, title: "Auto"),
                                             (value: 256, title: "Short"),
                                             (value: 512, title: "Medium"),
                                             (value: 1024, title: "Long")],
                                   selection: $maxTokens)
                        .listRowBackground(Color.clear)
                        .listRowInsets(EdgeInsets(top: 0, leading: 0, bottom: 0, trailing: 0))
                }
                Section {
                    VStack(alignment: .leading) {
                        // Same name as Settings — "Creativity" read as an
                        // invitation to turn it up, which is the wrong advice
                        // for first aid and navigation.
                        HStack {
                            Text("Answer style")
                            Spacer()
                            Text(temperature <= 0.45 ? "Precise"
                                 : temperature <= 0.9 ? "Balanced" : "Varied")
                                .foregroundStyle(Nomad.faint)
                        }
                        Slider(value: $temperature, in: 0.1...1.5, step: 0.1)
                            .tint(Nomad.ember)
                    }
                } footer: {
                    Text("Lower = focused and factual. Higher = varied and surprising.")
                }
            }
            .navigationTitle("Chat Controls")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
        }
    }
}
