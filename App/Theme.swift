import SwiftUI
import UIKit

/// Nomad design system — "Alpine Minimalism" from the Stitch walkthrough.
/// Porcelain daylight surfaces, obsidian text, one safety-ember accent.
/// Dark mode is the "blackout" variant: deep slate night surfaces.
enum Nomad {
    // MARK: Brand accents (same in both modes)
    /// Tactical Ember / Safety Orange — the one interactive accent.
    static let ember = Color(red: 1.0, green: 0.37, blue: 0.12)        // #FF5E1E
    /// Glacial Water — secondary telemetry accent.
    static let glacial = Color(red: 0.055, green: 0.65, blue: 0.91)    // #0EA5E9
    /// Alpine Meadow — success / healthy states.
    static let meadow = Color(red: 0.063, green: 0.73, blue: 0.51)     // #10B981

    // MARK: Adaptive surfaces
    /// Base canvas: porcelain by day, blackout slate by night.
    /// The light value used to be #F8FAFC, two shades off white — against white
    /// cards with an 8% hairline the cards dissolved into the page. A page has
    /// to be darker than what sits on it.
    /// #F8F9FF — a COOL blue-white, not a neutral grey. This is most of why the
    /// Stitch screens read as easier on the eye than ours did: the page is
    /// faintly blue, the text is faintly blue-black, and the contrast between
    /// them is cleaner than grey-on-grey at the same lightness.
    static let canvas = adaptive(light: UIColor(red: 0.973, green: 0.976, blue: 1.0, alpha: 1),    // #F8F9FF
                                 dark: UIColor(red: 0.063, green: 0.078, blue: 0.102, alpha: 1))   // #10141A
    /// Cards: alabaster white / raised night slate.
    static let card = adaptive(light: .white,
                               dark: UIColor(red: 0.102, green: 0.129, blue: 0.169, alpha: 1))     // #1A212B
    /// A card the user has chosen — an ember wash over the card surface.
    /// Mixed rather than layered as a translucent overlay so the surface stays
    /// opaque and the mix is tuned per theme: 8% ember over white reads as a
    /// warm paper tint, while the night slate needs a little more to register
    /// at all against #1A212B.
    static let cardSelected = adaptive(light: UIColor(red: 1.0, green: 0.965, blue: 0.945, alpha: 1),  // #FFF6F1
                                       dark: UIColor(red: 0.176, green: 0.141, blue: 0.129, alpha: 1)) // #2D2421
    /// Subtle fills (chips, input wells).
    /// Darkened in step with the canvas: a well has to stay recessed against
    /// the page as well as against a white card, or the unselected chips in a
    /// chip bar end up looking raised off the background.
    static let well = adaptive(light: UIColor(red: 0.902, green: 0.925, blue: 0.953, alpha: 1),    // #E6ECF3
                               dark: UIColor(red: 0.141, green: 0.173, blue: 0.22, alpha: 1))      // #242C38
    /// Ground on the map.
    ///
    /// Its own colour rather than `well`, which it used to borrow. When `well`
    /// was darkened to fix white cards dissolving into the page, every landmass
    /// on the map darkened with it — a surface meant for chips and input wells
    /// was also painting continents.
    static let land = adaptive(light: UIColor(red: 0.961, green: 0.957, blue: 0.957, alpha: 1), // #F5F4F4
                               dark: UIColor(red: 0.141, green: 0.173, blue: 0.22, alpha: 1))   // #242C38
    /// Chips that sit directly on the canvas rather than on a card.
    ///
    /// A step darker than `well` on purpose. The same fill reads lighter on the
    /// page than it does on a white card, so the chip bar and the Download
    /// button — both `well`, both genuinely the same hex — looked like two
    /// different greys. This matches what the eye compares, not what the hex
    /// says. Dark mode doesn't have the problem, so it keeps the well value.
    static let chip = adaptive(light: UIColor(red: 0.863, green: 0.890, blue: 0.925, alpha: 1),    // #DCE3EC
                               dark: UIColor(red: 0.141, green: 0.173, blue: 0.22, alpha: 1))      // #242C38
    /// #EFF4FF — a tile INSIDE a card: the latitude/longitude boxes, the
    /// sunrise/sunset pair. A step up from the page, a step down from the card.
    static let tile = adaptive(light: UIColor(red: 0.937, green: 0.957, blue: 1.0, alpha: 1),      // #EFF4FF
                               dark: UIColor(red: 0.125, green: 0.153, blue: 0.196, alpha: 1))     // #202732
    /// #213145 — the hero card. Deliberately the only near-black surface in
    /// daylight, so whatever sits on it is unmissable.
    ///
    /// ⚠️ In the dark theme that logic INVERTS. This used to be #141A23 —
    /// darker than both the cards (#1A212B) and the page (#10141A) — which
    /// made the one card meant to grab you the most recessed thing on the
    /// screen. On a dark page the prominent surface is the LIGHTEST one, so
    /// the hero is now a clear step above the cards rather than below them.
    static let inverse = adaptive(light: UIColor(red: 0.129, green: 0.192, blue: 0.271, alpha: 1),  // #213145
                                  dark: UIColor(red: 0.169, green: 0.212, blue: 0.278, alpha: 1))   // #2B3647
    /// #EAF1FF — text on `inverse`.
    static let onInverse = adaptive(light: UIColor(red: 0.918, green: 0.945, blue: 1.0, alpha: 1),
                                    dark: UIColor(red: 0.918, green: 0.945, blue: 1.0, alpha: 1))
    /// #FFDAD6 / #93000A — a warning block. Not `error`: this is the soft
    /// container the design uses for "read this before you act", not a failure.
    static let alertFill = adaptive(light: UIColor(red: 1.0, green: 0.855, blue: 0.839, alpha: 1),
                                    dark: UIColor(red: 0.29, green: 0.11, blue: 0.10, alpha: 1))
    static let onAlert = adaptive(light: UIColor(red: 0.576, green: 0.0, blue: 0.039, alpha: 1),
                                  dark: UIColor(red: 1.0, green: 0.718, blue: 0.69, alpha: 1))

    /// #D3E4FE — the design's visible keyline on inputs and chips. Distinct
    /// from `hairline`: that is a near-invisible 12% black edge, this is a pale
    /// blue the design uses deliberately, and it is what makes their search
    /// field read as an input rather than as a floating card.
    static let keyline = adaptive(light: UIColor(red: 0.827, green: 0.894, blue: 0.996, alpha: 1),
                                  dark: UIColor(white: 1, alpha: 0.12))
    /// The rule INSIDE a card — a pale blue from the same family as `keyline`,
    /// never a grey hairline (that is a 12% black edge meant for the outside
    /// of things).
    ///
    /// The design's literal token here is `surface-container-low` (#EFF4FF),
    /// but against a pure white card that is almost no contrast at all and
    /// vanished on the device. #DCE9FF is the next step up the same ramp
    /// (`surface-container-high`) and actually separates two rows.
    static let divider = adaptive(light: UIColor(red: 0.863, green: 0.914, blue: 1.0, alpha: 1), // #DCE9FF
                                  dark: UIColor(white: 1, alpha: 0.10))
    /// #FFDBD0 — pale ember, for small text on the dark hero. Full-strength
    /// ember on #213145 is loud and slightly hard to read at label size.
    static let emberPale = Color(red: 1.0, green: 0.859, blue: 0.816)

    /// Hairline borders.
    static let hairline = adaptive(light: UIColor(red: 0.059, green: 0.09, blue: 0.165, alpha: 0.12),
                                   dark: UIColor(white: 1, alpha: 0.08))

    // MARK: Adaptive text
    /// Obsidian headlines / porcelain-on-night.
    static let ink = adaptive(light: UIColor(red: 0.043, green: 0.110, blue: 0.188, alpha: 1),     // #0B1C30
                              dark: UIColor(red: 0.918, green: 0.945, blue: 1.0, alpha: 1))        // #EAF1FF
    /// Secondary slate prose.
    static let slate = adaptive(light: UIColor(red: 0.2, green: 0.255, blue: 0.333, alpha: 1),     // #334155
                                dark: UIColor(red: 0.58, green: 0.64, blue: 0.72, alpha: 1))
    /// Tertiary labels.
    static let faint = adaptive(light: UIColor(red: 0.392, green: 0.455, blue: 0.545, alpha: 1),   // #64748B
                                dark: UIColor(red: 0.42, green: 0.48, blue: 0.55, alpha: 1))

    private static func adaptive(light: UIColor, dark: UIColor) -> Color {
        Color(UIColor { $0.userInterfaceStyle == .dark ? dark : light })
    }

    // MARK: Type ramp
    //
    // Three real families, bundled, from the Stitch "Nomad Minimalist Alpine"
    // system. These used to be SF stand-ins, which is why every screen read as
    // default iOS: SF is an excellent typeface and it is the one every other
    // app on the phone is also using.
    //
    //   Space Grotesk      headlines — geometric, tight, a little technical
    //   Plus Jakarta Sans  body — open apertures, tall x-height, easy outdoors
    //   JetBrains Mono     labels and telemetry — tabular figures that align
    //
    // ⚠️ Every face must be listed in UIAppFonts in OfflineAI-Info.plist. A
    // missing entry does NOT crash: iOS silently substitutes the system font,
    // which looks like the design failing rather than like a bug.
    //
    // Space Grotesk ships no static SemiBold, so 600 maps to Bold. The sizes
    // and tracking below are the design's own scale, not approximations.

    private static func grotesk(_ size: CGFloat, _ weight: Font.Weight) -> Font {
        let face: String
        switch weight {
        case .bold, .heavy, .black, .semibold: face = "SpaceGrotesk-Bold"
        case .medium:                          face = "SpaceGrotesk-Medium"
        default:                               face = "SpaceGrotesk-Regular"
        }
        return .custom(face, size: size)
    }

    private static func jakarta(_ size: CGFloat, _ weight: Font.Weight) -> Font {
        let face: String
        switch weight {
        case .bold, .heavy, .black: face = "PlusJakartaSans-Bold"
        case .semibold:             face = "PlusJakartaSans-SemiBold"
        case .medium:               face = "PlusJakartaSans-Medium"
        default:                    face = "PlusJakartaSans-Regular"
        }
        return .custom(face, size: size)
    }

    private static func mono(_ size: CGFloat, _ weight: Font.Weight) -> Font {
        let face: String
        switch weight {
        case .bold, .heavy, .black, .semibold: face = "JetBrainsMono-SemiBold"
        case .medium:                          face = "JetBrainsMono-Medium"
        default:                               face = "JetBrainsMono-Regular"
        }
        return .custom(face, size: size)
    }

    /// Headline — geometric, tight. Space Grotesk.
    static func headline(_ size: CGFloat) -> Font { grotesk(size, .bold) }
    /// Body prose. Plus Jakarta Sans.
    static func body(_ size: CGFloat = 15, weight: Font.Weight = .regular) -> Font {
        jakarta(size, weight)
    }
    /// Telemetry / tier labels — uppercase mono. JetBrains Mono.
    static func label(_ size: CGFloat = 12, weight: Font.Weight = .medium) -> Font {
        mono(size, weight)
    }

    // The named steps from the design, for when a screen should match it exactly.
    /// 34/40, −0.02em — screen titles.
    static let displayLG = grotesk(34, .bold)
    /// 30/38, −0.02em
    static let headlineLG = grotesk(30, .bold)
    /// 22/28, −0.01em — card titles.
    static let headlineMD = grotesk(22, .bold)
    /// 18/24 — list row titles.
    static let headlineSM = grotesk(18, .bold)
    /// 17/24, −0.01em — chat and long prose.
    static let bodyLG = jakarta(17, .regular)
    /// 15/22 — default body.
    static let bodyMD = jakarta(15, .regular)
    /// 13/18 — captions and supporting lines.
    static let bodySM = jakarta(13, .regular)
    /// 16 — chat messages, both sides of the thread.
    ///
    /// The one size NOT in the design's ramp (13 / 15 / 17), and deliberate:
    /// 15 is the design's own chat size but reads small against multi-paragraph
    /// answers, while 17 — the manual's reading size — made the ember bubbles
    /// heavy. It is defined here, once, rather than typed into the view, so it
    /// stays one considered exception instead of a loose number.
    static let bodyMessage = jakarta(16, .regular)
    /// 12/16, +0.04em — section labels.
    static let labelMD = mono(12, .medium)
    /// 10/14, +0.06em — chips and the smallest telemetry.
    static let labelSM = mono(10, .semibold)

    /// Tracking that goes with `labelMD` / `labelSM`. SwiftUI has no per-font
    /// letter spacing, so it is applied at the call site with `.tracking()`.
    static let labelMDTracking: CGFloat = 0.48   // 0.04em at 12pt
    static let labelSMTracking: CGFloat = 0.60   // 0.06em at 10pt

    // MARK: Shape language
    //
    // Tighter than before. The design uses 8 for small controls, 12 for cards
    // and 16 for sheets; we were at 16 for everything, which reads soft and
    // generic at small sizes.
    static let chipRadius: CGFloat = 8
    static let cardRadius: CGFloat = 12
    static let sheetRadius: CGFloat = 16
}

/// A card: white surface, soft double shadow, no border.
///
/// The shadow is the design's own — `0 8px 30px rgba(15,23,42,.05)` plus
/// `0 1px 3px rgba(15,23,42,.04)`. A wide, very faint ambient layer for lift,
/// and a tight, slightly darker one for the contact edge.
///
/// Our cards used a 12% hairline and no shadow, which is why they read as
/// boxes drawn on a page rather than objects resting on it. Hairlines stay for
/// DARK mode, where a shadow on a near-black background is invisible and an
/// edge is the only thing separating a card from the page.
struct NomadCard: ViewModifier {
    @Environment(\.colorScheme) private var scheme
    var radius: CGFloat = Nomad.cardRadius
    var fill: Color? = nil

    func body(content: Content) -> some View {
        content
            .background(fill ?? Nomad.card,
                        in: RoundedRectangle(cornerRadius: radius, style: .continuous))
            // A keyline AND a small shadow — that is what the screens actually
            // use (`border border-surface-variant/60 shadow-sm`). An earlier
            // version took the big double shadow from the design notes' prose
            // and dropped the border, which left the cards looking soft and
            // edgeless against a near-white page.
            .overlay {
                RoundedRectangle(cornerRadius: radius, style: .continuous)
                    .strokeBorder(scheme == .dark ? Nomad.hairline : Nomad.keyline.opacity(0.6),
                                  lineWidth: 1)
            }
            .shadow(color: scheme == .dark ? .clear : Color.black.opacity(0.05),
                    radius: 2, x: 0, y: 1)
    }
}

extension View {
    /// The standard card surface. Pass a fill to tint it (a selected row, the
    /// dark hero card) while keeping the same shape and lift.
    func nomadCard(radius: CGFloat = Nomad.cardRadius, fill: Color? = nil) -> some View {
        modifier(NomadCard(radius: radius, fill: fill))
    }
}

/// The app's own segmented control.
///
/// Replaces `.pickerStyle(.segmented)`, which is UIKit's `UISegmentedControl`
/// and brought two problems with it: its labels are about 13pt against the
/// 17pt body text around them, and `.font()` can't reach inside it to fix that
/// because it isn't a SwiftUI view. It also draws its own pill, which inside a
/// Form row sat within the row's rounded card — a pill inside a pill.
///
/// This is the same chip language as the Chat / Photos / Voice bar in the
/// Models tab, so a choice between a few options looks the same wherever it
/// appears in the app.
struct NomadSegmented<Value: Hashable>: View {
    let options: [(value: Value, title: String)]
    @Binding var selection: Value

    var body: some View {
        HStack(spacing: 8) {
            ForEach(options, id: \.value) { option in
                let chosen = option.value == selection
                Button {
                    withAnimation(.easeOut(duration: 0.15)) { selection = option.value }
                    UIImpactFeedbackGenerator(style: .light).impactOccurred()
                } label: {
                    Text(option.title)
                        .font(.system(size: 15, weight: .semibold))
                        .lineLimit(1)
                        // Four options on a narrow phone would otherwise clip
                        // "Medium" rather than shrink it.
                        .minimumScaleFactor(0.8)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 10)
                        .background(chosen ? Nomad.ember : Nomad.chip, in: Capsule())
                        .foregroundStyle(chosen ? .white : Nomad.slate)
                }
                .buttonStyle(.plain)
            }
        }
    }
}

/// Full-width safety-ember pill — the primary CTA everywhere.
struct EmberButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 17, weight: .semibold))
            .foregroundStyle(.white)
            .frame(maxWidth: .infinity)
            .frame(height: 52)
            .background(Nomad.ember, in: Capsule())
            .scaleEffect(configuration.isPressed ? 0.98 : 1)
            .animation(.easeOut(duration: 0.15), value: configuration.isPressed)
    }
}

/// Frosted status chip with a colored signal dot (NOMAD AI · OFFLINE READY).
struct SignalChip: View {
    let text: String
    let dot: Color
    var onDark = true

    var body: some View {
        HStack(spacing: 6) {
            Circle().fill(dot).frame(width: 7, height: 7)
            Text(text)
                .font(Nomad.label(10))
                .tracking(1.2)
        }
        .padding(.horizontal, 11)
        .padding(.vertical, 6)
        .background(onDark ? Color.black.opacity(0.4) : Color.white.opacity(0.85), in: Capsule())
        .overlay(Capsule().strokeBorder(onDark ? Color.white.opacity(0.12) : Color.black.opacity(0.08)))
        .foregroundStyle(onDark ? Color.white : Nomad.ink)
    }
}

/// The app header from the Stitch designs: brand mark, name, a live status
/// chip, and the SOS action. Shared rather than per-screen, because a header
/// that changes shape between tabs is the main thing that made the app read as
/// assembled rather than designed.
///
/// It replaces SwiftUI's large navigation title. That title is handsome and it
/// is also the single most recognisable "default iOS app" signal there is.
struct NomadHeader: View {
    /// Short status, e.g. "OFFLINE GPS" or "OFFLINE LIBRARY · 100% LOCAL".
    let status: String
    /// Colour of the status dot — meadow when something is healthy and live.
    var statusDot: Color = Nomad.meadow
    /// SOS opens from the header itself rather than being wired up per screen:
    /// it is the same sheet everywhere, and a screen that forgot to pass a
    /// handler would have shipped a dead emergency button.
    @State private var showSOS = false

    var body: some View {
        HStack(spacing: 10) {
            // Palette, not monochrome: in monochrome a .circle.fill symbol
            // draws its inner glyph as a cutout, so the arrow is whatever
            // happens to be behind it. That reads as white on the light canvas
            // by accident, and goes dark the moment the surface does.
            Image(systemName: "location.north.circle.fill")
                .font(.system(size: 26))
                .symbolRenderingMode(.palette)
                .foregroundStyle(.white, Nomad.ember)

            Text("Nomad AI")
                .font(Nomad.headline(20))
                .foregroundStyle(Nomad.ink)

            Spacer(minLength: 8)

            HStack(spacing: 6) {
                Circle().fill(statusDot).frame(width: 7, height: 7)
                Text(status)
                    .font(Nomad.labelSM)
                    .tracking(Nomad.labelSMTracking)
                    .foregroundStyle(Nomad.slate)
                    .lineLimit(1)
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
            .background(Nomad.tile, in: Capsule())

            Button { showSOS = true } label: {
                Text("SOS")
                    .font(Nomad.labelMD)
                    .tracking(Nomad.labelMDTracking)
                    .foregroundStyle(.white)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 7)
                    .background(Nomad.ember, in: Capsule())
            }
            .buttonStyle(.plain)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
        .background(Nomad.canvas)
        .sheet(isPresented: $showSOS) { SOSView() }
        #if DEBUG
        // `--sos` opens the sheet on launch, so it can be screenshotted
        // without a tap. Same reason as the other hooks.
        .onAppear {
            if ProcessInfo.processInfo.arguments.contains("--sos") { showSOS = true }
        }
        #endif
    }
}

/// A hairline rule inside a card.
///
/// NOT `Divider()`. SwiftUI's divider is one PIXEL tall, which on a 3x screen
/// is a third of a point — at any pale colour it is invisible on the device
/// even though it shows up fine in a screenshot viewed at 100%. This is a
/// genuine 1pt rule.
struct NomadDivider: View {
    var body: some View {
        Rectangle()
            .fill(Nomad.divider)
            .frame(height: 1)
    }
}

/// A small mono pill sitting above a page title — "100% OFFLINE",
/// "REPRODUCED IN FULL", "CHAPTER 7".
///
/// Pass `icon: nil` for the dot form the design uses on the critical badge.
struct NomadBadge: View {
    let text: String
    let tint: Color
    /// Nil fills with the tint at 12%, which is the design's treatment for
    /// every badge except the alert one — that has its own pale pink.
    var fill: Color? = nil
    var icon: String? = "checkmark.seal.fill"

    var body: some View {
        HStack(spacing: icon == nil ? 6 : 5) {
            if let icon {
                Image(systemName: icon).font(.system(size: 10))
            } else {
                Circle().frame(width: 6, height: 6)
            }
            Text(text)
                .font(Nomad.labelSM)
                .tracking(Nomad.labelSMTracking)
        }
        .foregroundStyle(tint)
        .padding(.horizontal, 10)
        .padding(.vertical, 5)
        .background(fill ?? tint.opacity(0.12), in: Capsule())
    }
}

/// The card that opens every reading screen: badges, the Space Grotesk title,
/// an optional one-line summary, then a rule and an ember meta row.
///
/// One component rather than a copy per screen — the article, the manual, the
/// chapter, the published document and both index screens all open with this,
/// and when they each had their own copy three of them quietly drifted out of
/// the design (no card at all, just a label and a line of text).
struct NomadPageHeader<Badges: View>: View {
    private let title: String
    private let titleSize: CGFloat
    private let summary: String?
    private let metaIcon: String?
    private let metaText: String?
    private let badges: Badges

    init(title: String,
         titleSize: CGFloat = 28,
         summary: String? = nil,
         metaIcon: String? = nil,
         metaText: String? = nil,
         @ViewBuilder badges: () -> Badges) {
        self.title = title
        self.titleSize = titleSize
        self.summary = summary
        self.metaIcon = metaIcon
        self.metaText = metaText
        self.badges = badges()
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 8) {
                badges
                Spacer(minLength: 0)
            }

            Text(title)
                .font(Nomad.headline(titleSize))
                .foregroundStyle(Nomad.ink)
                .fixedSize(horizontal: false, vertical: true)

            if let summary {
                Text(summary)
                    .font(Nomad.bodyMD)
                    .foregroundStyle(Nomad.slate)
                    .fixedSize(horizontal: false, vertical: true)
            }

            if let metaText {
                NomadDivider()
                HStack(spacing: 6) {
                    if let metaIcon {
                        Image(systemName: metaIcon).font(.system(size: 12))
                    }
                    Text(metaText)
                        .font(Nomad.labelMD)
                        .tracking(Nomad.labelMDTracking)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .foregroundStyle(Nomad.ember)
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .nomadCard()
    }
}

/// A small uppercase mono label marking a section, as the design uses above
/// every group ("FIELD MANUALS", "POSITION TELEMETRY").
struct NomadSectionLabel: View {
    let text: String
    var trailing: String? = nil

    var body: some View {
        HStack {
            Text(text)
                .font(Nomad.labelMD)
                .tracking(Nomad.labelMDTracking)
                .foregroundStyle(Nomad.slate)
            Spacer()
            if let trailing {
                Text(trailing)
                    .font(Nomad.labelSM)
                    .tracking(Nomad.labelSMTracking)
                    .foregroundStyle(Nomad.faint)
            }
        }
    }
}

/// A horizontal row of filter chips — the "topics" grouping from the manual
/// screen. The selected chip is the dark inverse surface; the rest are plain
/// cards.
struct NomadChipBar<T: Hashable>: View {
    let items: [(value: T, title: String)]
    @Binding var selection: T

    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(items, id: \.value) { item in
                    let chosen = item.value == selection
                    Button {
                        withAnimation(.easeOut(duration: 0.15)) { selection = item.value }
                        UIImpactFeedbackGenerator(style: .light).impactOccurred()
                    } label: {
                        Text(item.title)
                            .font(Nomad.labelSM)
                            .tracking(Nomad.labelSMTracking)
                            .foregroundStyle(chosen ? Nomad.canvas : Nomad.slate)
                            .padding(.horizontal, 14)
                            .frame(height: 28)
                            .background(chosen ? Nomad.ink : Nomad.tile, in: Capsule())
                            .overlay {
                                if !chosen {
                                    Capsule().strokeBorder(Nomad.keyline, lineWidth: 1)
                                }
                            }
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 16)
        }
    }
}
