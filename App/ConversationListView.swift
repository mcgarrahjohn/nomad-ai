import SwiftUI

struct ConversationListView: View {
    @EnvironmentObject var chatStore: ChatStore
    @Environment(\.dismiss) private var dismiss
    @State private var renameTarget: Conversation?
    @State private var renameText = ""

    var body: some View {
        NavigationStack {
            List {
                ForEach(chatStore.conversations) { conv in
                    Button {
                        chatStore.select(conv.id)
                        dismiss()
                    } label: {
                        VStack(alignment: .leading, spacing: 3) {
                            HStack {
                                Text(conv.title)
                                    .font(.body.weight(conv.id == chatStore.currentID ? .semibold : .regular))
                                    .lineLimit(1)
                                Spacer()
                                if conv.id == chatStore.currentID {
                                    Image(systemName: "checkmark")
                                        .font(.caption.weight(.bold))
                                        .foregroundStyle(Color.accentColor)
                                }
                            }
                            Text("\(conv.messages.count) messages · \(conv.updatedAt.formatted(.relative(presentation: .named)))")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    }
                    .foregroundStyle(.primary)
                    .contextMenu {
                        Button {
                            renameTarget = conv
                            renameText = conv.title
                        } label: {
                            Label("Rename", systemImage: "pencil")
                        }
                        ShareLink(item: conv.exportText) {
                            Label("Share Transcript", systemImage: "square.and.arrow.up")
                        }
                        Button(role: .destructive) {
                            chatStore.delete(conv.id)
                        } label: {
                            Label("Delete", systemImage: "trash")
                        }
                    }
                }
                .onDelete { offsets in
                    for offset in offsets {
                        chatStore.delete(chatStore.conversations[offset].id)
                    }
                }
            }
            .navigationTitle("Chats")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("Done") { dismiss() }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        chatStore.newChat()
                        dismiss()
                    } label: {
                        Image(systemName: "square.and.pencil")
                    }
                }
            }
        }
        .presentationDetents([.medium, .large])
        .alert("Rename Chat", isPresented: Binding(
            get: { renameTarget != nil },
            set: { if !$0 { renameTarget = nil } }
        )) {
            TextField("Title", text: $renameText)
            Button("Save") {
                if let target = renameTarget {
                    chatStore.rename(target.id, to: renameText)
                }
                renameTarget = nil
            }
            Button("Cancel", role: .cancel) { renameTarget = nil }
        }
    }
}
