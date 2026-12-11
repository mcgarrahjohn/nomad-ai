import SwiftUI
import UIKit

/// The four-screen walkthrough from the Stitch "Nomad Minimalist Alpine" design:
/// full-bleed photography, frosted status chips, a dark grounding gradient,
/// and a single safety-ember CTA.
struct OnboardingView: View {
    @Binding var isPresented: Bool
    @State private var page = 0

    private struct Slide {
        let image: String
        let title: String
        let subtitle: String
    }

    private let slides: [Slide] = [
        Slide(image: "onboarding-local",
              title: "100% Local & Private",
              subtitle: "Zero data leaves your device.\nComplete offline privacy in any space."),
        Slide(image: "onboarding-zero",
              title: "Zero Connection AI",
              subtitle: "Frontier AI operating\n100% locally on your device."),
        Slide(image: "onboarding-blackout",
              title: "Blackout Ready",
              subtitle: "Grid-independent knowledge cached\nlocally on your device."),
        Slide(image: "onboarding-survival",
              title: "Survival Intelligence",
              subtitle: "Field-tested first aid, offline navigation,\nand crisis protocols."),
    ]

    var body: some View {
        ZStack {
            TabView(selection: $page) {
                ForEach(slides.indices, id: \.self) { i in
                    slideImage(slides[i].image).tag(i)
                }
            }
            .tabViewStyle(.page(indexDisplayMode: .never))
            .ignoresSafeArea()
            .animation(.easeInOut(duration: 0.3), value: page)

            // Grounding gradient so white text always reads over photography.
            LinearGradient(stops: [
                .init(color: .clear, location: 0.36),
                .init(color: Color(red: 0.063, green: 0.078, blue: 0.102).opacity(0.65), location: 0.62),
                .init(color: Color(red: 0.063, green: 0.078, blue: 0.102).opacity(0.92), location: 1.0),
            ], startPoint: .top, endPoint: .bottom)
            .ignoresSafeArea()
            .allowsHitTesting(false)

            VStack {
                HStack {
                    brandMark
                    Spacer()
                    SignalChip(text: "OFFLINE READY", dot: Nomad.meadow)
                }
                .padding(.horizontal, 24)
                .padding(.top, 8)

                Spacer()

                // 6pt between each item rather than 0. The block is anchored to
                // the bottom, so four gaps of 6 lift the title about 24pt and
                // give the whole stack room to breathe — the elements were
                // separated only by their own bottom padding and sat tight.
                VStack(spacing: 6) {
                    Text(slides[page].title)
                        .font(Nomad.headline(30))
                        .foregroundStyle(.white)
                        .multilineTextAlignment(.center)
                        .padding(.bottom, 10)
                        .id("title\(page)")
                    Text(slides[page].subtitle)
                        .font(.system(size: 15))
                        .foregroundStyle(Color(red: 0.8, green: 0.84, blue: 0.88))
                        .multilineTextAlignment(.center)
                        .lineSpacing(3)
                        .padding(.horizontal, 36)
                        .padding(.bottom, 22)
                        .id("sub\(page)")

                    // Pips: active page is a wide ember pill.
                    HStack(spacing: 8) {
                        ForEach(slides.indices, id: \.self) { i in
                            Capsule()
                                .fill(i == page ? Nomad.ember : Color.white.opacity(0.3))
                                .frame(width: i == page ? 32 : 8, height: 8)
                        }
                    }
                    .animation(.spring(duration: 0.35), value: page)
                    .padding(.bottom, 24)

                    Button(page == slides.count - 1 ? "Get Started →" : "Next →") {
                        if page < slides.count - 1 {
                            page += 1
                        } else {
                            finish()
                        }
                    }
                    .buttonStyle(EmberButtonStyle())
                    .padding(.horizontal, 28)
                    .padding(.bottom, 10)

                    Button("Skip") { finish() }
                        .font(.system(size: 15, weight: .medium))
                        .foregroundStyle(Color.white.opacity(0.65))
                        .padding(.vertical, 8)
                        .opacity(page == slides.count - 1 ? 0 : 1)
                }
                .padding(.bottom, 16)
            }
        }
        .statusBarHidden()
    }

    /// The real header mark rather than a text chip, so the first thing
    /// someone sees is the same logo every screen behind it carries.
    ///
    /// The capsule is light, not the dark one the status chip uses, so the
    /// wordmark can stay Nomad.ink like it is on every other screen. Ink on a
    /// dark capsule would be unreadable, and white would make this the one
    /// place in the app where the logo is a different colour. Carrying the
    /// light surface up here keeps the mark identical instead.
    private var brandMark: some View {
        HStack(spacing: 7) {
            Image(systemName: "location.north.circle.fill")
                .font(.system(size: 16))
                .foregroundStyle(Nomad.ember)
            Text("Nomad AI")
                .font(Nomad.headline(15))
                .foregroundStyle(Nomad.ink)
        }
        .padding(.horizontal, 11)
        .padding(.vertical, 6)
        .background(Color.white.opacity(0.92), in: Capsule())
        .overlay(Capsule().strokeBorder(Color.black.opacity(0.06)))
    }

    @ViewBuilder
    private func slideImage(_ name: String) -> some View {
        GeometryReader { geo in
            Image(name)
                .resizable()
                .aspectRatio(contentMode: .fill)
                .frame(width: geo.size.width, height: geo.size.height)
                .clipped()
        }
        .ignoresSafeArea()
    }

    private func finish() {
        UIImpactFeedbackGenerator(style: .medium).impactOccurred()
        withAnimation(.easeOut(duration: 0.3)) { isPresented = false }
        UserDefaults.standard.set(true, forKey: "hasOnboarded")
    }
}
