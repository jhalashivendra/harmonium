import SwiftUI

private extension Color {
    static let ink = Color(nsColor: NSColor(hex: 0x201913))
    static let ivory = Color(nsColor: NSColor(hex: 0xf8efe1))
    static let honey = Color(nsColor: NSColor(hex: 0xf4bd78))
    static let soft = Color(nsColor: NSColor(hex: 0xbfb6a8))
}

struct Console: View {
    @ObservedObject var player: Player

    var body: some View {
        VStack(spacing: 0) {
            header
                .padding(.top, 12)
            InstrumentView(player: player)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .shadow(color: .black.opacity(0.52), radius: 14, y: 10)
                .padding(.top, 5)
                .padding(.bottom, 28)
            controls
            Rectangle().fill(Color.white.opacity(0.10)).frame(height: 1)
                .padding(.top, 24)
            footer.frame(height: 60)
        }
        .padding(.horizontal, 36)
        .background(
            RadialGradient(colors: [Color(nsColor: NSColor(hex: 0x302922)),
                                    Color(nsColor: NSColor(hex: 0x1c1c1c)),
                                    Color(nsColor: NSColor(hex: 0x161618))],
                           center: UnitPoint(x: 0.48, y: 0.28), startRadius: 10, endRadius: 660)
                .ignoresSafeArea()
        )
        .foregroundStyle(Color.ivory)
        .font(.system(size: 14, weight: .medium))
        .preferredColorScheme(.dark)
        .tint(.honey)
        .overlay {
            if player.showGuide {
                ZStack {
                    Color.black.opacity(0.6).ignoresSafeArea()
                        .onTapGesture { player.showGuide = false }
                    Guide { player.showGuide = false }
                }
            }
        }
    }

    private var header: some View {
        HStack(spacing: 13) {
            Lotus().frame(width: 44, height: 40).accessibilityHidden(true)
            Text("Harmonium")
                .font(.custom("IowanOldStyle-Bold", size: 35))
                .tracking(-1.1)
            Spacer()
            HStack(spacing: 9) {
                Button(action: player.toggleMute) {
                    Image(systemName: player.volume == 0 ? "speaker.slash.fill" : "speaker.wave.2.fill")
                        .foregroundStyle(Color.soft).frame(width: 24, height: 26)
                }
                .buttonStyle(.plain)
                .help(player.volume == 0 ? "Unmute" : "Mute")
                .accessibilityLabel(player.volume == 0 ? "Unmute" : "Mute")
                Slider(value: $player.volume, in: 0...1)
                    .controlSize(.small).frame(width: 125)
                    .accessibilityLabel("Volume")
            }
            Rectangle().fill(Color.white.opacity(0.15)).frame(width: 1, height: 22)
                .padding(.horizontal, 9)
            Button {
                player.silence()
                player.showGuide = true
            } label: {
                Label("How to play", systemImage: "questionmark.circle")
                    .font(.system(size: 13, weight: .medium))
                    .padding(.horizontal, 14).frame(height: 34)
                    .background(Color.white.opacity(0.055), in: Capsule())
                    .overlay(Capsule().stroke(Color.white.opacity(0.14)))
            }
            .buttonStyle(.plain)
        }.frame(height: 50)
    }

    private var controls: some View {
        GeometryReader { proxy in
            let unit = (proxy.size.width-88)/10
            HStack(spacing: 22) {
                group("Bellows", width: unit*2.64) {
                    Selector(second: $player.automatic, options: ["Hinge", "Auto"], icons: ["laptopcomputer", "infinity"])
                }
                group("Reeds", width: unit*2.24) {
                    Selector(second: $player.doubleReed, options: ["Single", "Double"])
                }
                group("Tonic · Sa", width: unit*1.34) {
                    Menu {
                        ForEach(KeyMap.tones.indices, id: \.self) { index in
                            Button {
                                player.tuning.tonic = index
                            } label: {
                                if index == player.tuning.tonic {
                                    Label(KeyMap.tones[index], systemImage: "checkmark")
                                } else { Text(KeyMap.tones[index]) }
                            }
                        }
                    } label: {
                        HStack {
                            Text(KeyMap.tones[player.tuning.tonic]).fontWeight(.semibold)
                            Spacer()
                            Image(systemName: "chevron.up.chevron.down")
                                .font(.system(size: 11, weight: .semibold)).foregroundStyle(Color.soft)
                        }
                        .padding(.horizontal, 16).frame(maxHeight: .infinity).contentShape(Rectangle())
                    }
                    .menuStyle(.borderlessButton)
                    .menuIndicator(.hidden)
                    .accessibilityLabel("Set tonic")
                }
                group("Octave", width: unit*1.64) {
                    HStack(spacing: 0) {
                        octaveButton(-1)
                        Text(player.tuning.octave > 0 ? "+\(player.tuning.octave)" : "\(player.tuning.octave)")
                            .monospacedDigit().frame(maxWidth: .infinity)
                        octaveButton(1)
                    }
                }
                group("Labels", width: unit*2.14) {
                    Selector(second: $player.western, options: ["Sargam", "A B C"])
                }
            }
        }.frame(height: 66)
    }

    private func octaveButton(_ shift: Int) -> some View {
        Button { player.shift(shift) } label: {
            Image(systemName: shift > 0 ? "plus" : "minus")
                .font(.system(size: 13, weight: .semibold))
                .frame(width: 37, height: 38).contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(player.tuning.octave == shift*2)
        .help(shift > 0 ? "Octave up (→)" : "Octave down (←)")
        .accessibilityLabel(shift > 0 ? "Octave up" : "Octave down")
    }

    private func group<Content: View>(_ name: String, width: CGFloat,
                                      @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 9) {
            Text(name.uppercased()).font(.system(size: 11, weight: .semibold))
                .tracking(1.5).foregroundStyle(Color.soft).padding(.leading, 3)
            content().frame(width: width, height: 41)
                .background(Color.white.opacity(0.055), in: RoundedRectangle(cornerRadius: 10))
                .overlay(RoundedRectangle(cornerRadius: 10).stroke(Color.white.opacity(0.11)))
        }
        .frame(width: width)
    }

    @ViewBuilder private var footer: some View {
        HStack(spacing: 9) {
            if let error = player.audioError {
                Image(systemName: "exclamationmark.triangle").foregroundStyle(Color.honey)
                Text(error).lineLimit(2)
                Button("Retry audio", action: player.startAudio)
                Spacer()
            } else {
                Image(systemName: "wind").foregroundStyle(Color.honey).font(.system(size: 17))
                if player.fallback {
                    Text("\(player.sensorStatus). Auto is supplying air while we reconnect.")
                } else if player.automatic {
                    Text("Auto supplies continuous air. Hold any labeled key or drag across the keyboard.")
                } else {
                    Text("Hold a note and gently tilt the screen, or hold")
                    keyCap("Space", held: player.space)
                    Text("for air.")
                }
                Spacer()
                keyCap("Esc")
                Text("Silence")
            }
        }
        .font(.system(size: 13.5, weight: .regular))
        .foregroundStyle(Color.soft)
    }

    private func keyCap(_ label: String, held: Bool = false) -> some View {
        Text(label)
            .font(.system(size: 12, weight: .medium))
            .foregroundStyle(held ? Color.ink : Color.ivory)
            .padding(.horizontal, 8).frame(height: 23)
            .background(held ? Color.honey : Color.white.opacity(0.07), in: RoundedRectangle(cornerRadius: 5))
            .overlay(RoundedRectangle(cornerRadius: 5).stroke(Color.white.opacity(0.22)))
    }
}

private struct Selector: View {
    @Binding var second: Bool
    let options: [String]
    var icons: [String] = []

    var body: some View {
        HStack(spacing: 2) {
            ForEach(0..<2) { index in
                let selected = second == (index == 1)
                Button { second = index == 1 } label: {
                    HStack(spacing: 6) {
                        if !icons.isEmpty { Image(systemName: icons[index]) }
                        Text(options[index])
                    }
                    .lineLimit(1).minimumScaleFactor(0.83)
                    .font(.system(size: 13.5, weight: .semibold))
                    .foregroundStyle(selected ? Color.ink : Color.soft)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .background(selected ? Color.honey : Color.clear, in: RoundedRectangle(cornerRadius: 7))
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(selected ? .isSelected : [])
            }
        }
        .padding(3)
    }
}

private struct Lotus: View {
    var body: some View {
        Canvas { context, size in
            context.translateBy(x: size.width/2, y: size.height-4)
            for index in -2...2 {
                var petal = Path()
                let h = CGFloat(34 - abs(index)*5)
                petal.move(to: .zero)
                petal.addQuadCurve(to: CGPoint(x: 0, y: -h), control: CGPoint(x: -9, y: -h*0.55))
                petal.addQuadCurve(to: .zero, control: CGPoint(x: 9, y: -h*0.55))
                var layer = context
                layer.rotate(by: .degrees(Double(index)*32))
                layer.fill(petal, with: .linearGradient(
                    Gradient(colors: [.honey, Color(nsColor: NSColor(hex: 0xcb6037))]),
                    startPoint: CGPoint(x: 0, y: -h), endPoint: .zero))
                layer.stroke(petal, with: .color(.ink), lineWidth: 1.3)
            }
        }
    }
}

private struct Guide: View {
    var close: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 22) {
            HStack {
                Text("How to play").font(.custom("IowanOldStyle-Bold", size: 28))
                Spacer()
                Button(action: close) {
                    Text("Done").font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(Color.ink)
                        .padding(.horizontal, 18).frame(height: 34)
                        .background(Color.honey, in: Capsule())
                }
                .buttonStyle(.plain)
            }
            row("laptopcomputer", "Pump the bellows",
                "Hold Q and gently rock the screen a few degrees. Both directions refill the air gauge. Keep the screen comfortably open and never force the hinge.")
            row("wind", "Play without moving the lid",
                "Hold Space for air, or select Auto for continuous air. If the hinge sensor is unavailable, Auto takes over.")
            row("pianokeys", "Play a scale or a chord",
                "Try Q W E R T Y U I for Sa to Sa. Z X C V B N M and comma play the lower scale. Use the shortcuts on the black keys for the notes in between. Hold several keys together or drag across the keyboard.")
            row("slider.horizontal.3", "Tune the instrument",
                "Tonic sets the pitch of Sa. The left and right arrows shift octaves. Double adds a second, slightly detuned reed. Switch to A B C to see concert pitches.")
            row("speaker.slash", "Stop the sound",
                "Press Esc or switch away from Harmonium to release all notes.")
        }
        .frame(width: 480)
        .padding(30)
        .background(Color(nsColor: NSColor(hex: 0x262423)), in: RoundedRectangle(cornerRadius: 18))
        .overlay(RoundedRectangle(cornerRadius: 18).stroke(Color.white.opacity(0.14)))
        .shadow(radius: 25)
        .foregroundStyle(Color.ivory)
    }

    private func row(_ symbol: String, _ title: String, _ detail: String) -> some View {
        HStack(alignment: .top, spacing: 14) {
            Image(systemName: symbol).foregroundStyle(Color.honey)
                .font(.system(size: 18)).frame(width: 24)
            VStack(alignment: .leading, spacing: 5) {
                Text(title).font(.system(size: 15, weight: .semibold))
                Text(detail).font(.system(size: 14)).lineSpacing(2)
                    .foregroundStyle(Color.soft).fixedSize(horizontal: false, vertical: true)
            }
        }
    }
}
