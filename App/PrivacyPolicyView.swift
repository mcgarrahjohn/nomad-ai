import SwiftUI

/// The privacy policy, carried inside the app rather than linked out.
///
/// App Review guideline 5.1.1(i) wants the policy reachable from within the
/// app. A link to the website would satisfy that in letter and fail it in
/// spirit here: this is an app whose whole claim is that it works with no
/// signal, so the one screen that needed a connection would be the one about
/// privacy. The same text is published at getnomadai.app/privacy.html for the
/// URL field in App Store Connect.
struct PrivacyPolicyView: View {
    @Environment(\.dismiss) private var dismiss

    /// Kept as data so the sections stay in step with the published page.
    private struct Section: Identifiable {
        let id = UUID()
        let heading: String
        let body: String
        /// Rendered as their own rows rather than "• " inside the paragraph:
        /// inline bullets wrap back to the left margin and sit flush against
        /// each other, which reads as one squashed block.
        var bullets: [String] = []
        /// A closing paragraph after the bullets, where there is one.
        var after: String = ""
    }

    private let updated = "11 December 2026"

    private let sections: [Section] = [
        Section(heading: "The short version",
                body: """
                SEO Designs ("we", "us") operates the Nomad AI mobile \
                application. We collect nothing. There is no account, no \
                server of ours, no analytics and no tracking of any kind. \
                Nothing you type, say, photograph or go near is sent to us, \
                because there is nowhere for it to be sent.
                """),
        Section(heading: "What stays on your phone",
                body: """
                Your conversations, any photos or documents you attach, your \
                position and saved places, your downloaded models and map \
                regions, and your settings are all stored on the device and \
                never leave it. Deleting the app removes all of it.
                """),
        Section(heading: "When the app uses the network",
                body: "The app makes three kinds of request, all optional and all started by you:",
                bullets: [
                    "Downloading a model, once, from Hugging Face. After that the chat answers with the radio off.",
                    "Downloading a map region — streets from OpenStreetMap, terrain from AWS Terrain Tiles — for an area you choose before you travel.",
                    "A web search, only when you ask for one and only if a connection exists. The chat marks plainly when a result came from the web rather than from the phone.",
                ],
                after: """
                These go directly from your phone to those providers. We are \
                not in the middle and we receive nothing. Each provider will \
                see your IP address, as any website does.
                """),
        Section(heading: "Permissions, and why",
                body: "",
                bullets: [
                    "Location — to show where you are, which way you are facing and the way back. If you turn on trail recording it keeps running while the phone is in your pocket, which iOS marks with the blue status bar indicator. Your position is never transmitted.",
                    "Camera — only when you take a photo to ask about it. The photo is read by a model on the phone.",
                    "Microphone — only when you use voice typing. Speech is transcribed on the phone by Whisper.",
                ],
                after: "Every one of these can be refused, and the rest of the app keeps working."),
        Section(heading: "Children",
                body: """
                The app collects no personal information from anyone, children \
                included. There is nothing to request, correct or delete, \
                because we hold nothing.
                """),
        Section(heading: "First aid and survival material",
                body: """
                The bundled manuals are public-domain US Government works, \
                reproduced as published. They are reference, not a substitute \
                for training or professional help. Get to professional care \
                when you can.
                """),
        Section(heading: "Other services you may reach",
                body: """
                Downloading a model, a map region or a web result contacts \
                that provider directly, and their own privacy policy governs \
                what they do with the request. We have no control over them \
                and receive nothing back about it.
                """),
        Section(heading: "Changes",
                body: """
                If this policy ever changes, the new version will be \
                published at getnomadai.app/privacy.html and carried in the \
                next release of the app, with the date above updated.
                """),
        Section(heading: "Contact",
                body: """
                SEO Designs
                contact@seodesigns.com
                PO Box 590007, San Francisco, CA 94159
                """),
    ]

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    Text("Last updated \(updated)")
                        .font(Nomad.labelSM)
                        .tracking(Nomad.labelSMTracking)
                        .foregroundStyle(Nomad.faint)

                    ForEach(sections) { s in
                        VStack(alignment: .leading, spacing: 8) {
                            Text(s.heading)
                                .font(Nomad.headlineSM)
                                .foregroundStyle(Nomad.ink)
                            if !s.body.isEmpty {
                                Text(s.body)
                                    .font(Nomad.bodyMD)
                                    .foregroundStyle(Nomad.slate)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                            if !s.bullets.isEmpty {
                                VStack(alignment: .leading, spacing: 10) {
                                    ForEach(s.bullets, id: \.self) { line in
                                        HStack(alignment: .firstTextBaseline, spacing: 9) {
                                            Text("•").foregroundStyle(Nomad.ember)
                                            Text(line)
                                                .fixedSize(horizontal: false, vertical: true)
                                        }
                                        .font(Nomad.bodyMD)
                                        .foregroundStyle(Nomad.slate)
                                    }
                                }
                                .padding(.top, 2)
                            }
                            if !s.after.isEmpty {
                                Text(s.after)
                                    .font(Nomad.bodyMD)
                                    .foregroundStyle(Nomad.slate)
                                    .fixedSize(horizontal: false, vertical: true)
                                    .padding(.top, 2)
                            }
                        }
                        .padding(16)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .nomadCard()
                    }
                }
                .padding(16)
            }
            .background(Nomad.canvas)
            .navigationTitle("Privacy Policy")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Done") { dismiss() }
                        .font(Nomad.body(15, weight: .semibold))
                        .foregroundStyle(Nomad.ember)
                }
            }
        }
    }
}
