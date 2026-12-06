import SwiftUI

struct ConversationDetailView: View {
    let item: ConversationItem
    let level: String

    @EnvironmentObject private var learned: LearnedStore
    @StateObject private var player = ConversationPlayer()

    @AppStorage("conversationShowReading") private var showReading = true
    @AppStorage("conversationShowTranslation") private var showTranslation = true
    @State private var followPlayback = true

    private var learnedID: String {
        "conversation-\(item.id)"
    }

    private var isLearned: Bool {
        learned.isLearned(learnedID)
    }

    var body: some View {
        ScrollViewReader { proxy in
            ScrollView {
                VStack(spacing: 20) {
                    heroSection
                    controls

                    VStack(spacing: 12) {
                        ForEach(Array(item.lines.enumerated()), id: \.offset) { index, line in
                            bubble(line, index: index)
                                .id(lineID(index))
                        }
                    }

                    if let notes = item.notes {
                        notesSection(notes)
                    }

                    ReportMistakeButton(item: item.title, level: level, kind: "Conversation")
                }
                .padding()
                .padding(.bottom, 90)
            }
            .scrollEdgeEffectHidden(true, for: .bottom)
            // If the learner scrolls during playback, stop following so the page
            // doesn't pull them back; the "Follow" button turns it on again.
            .onScrollPhaseChange { _, phase in
                if phase == .interacting && player.isPlayingAll {
                    followPlayback = false
                }
            }
            .onChange(of: player.currentLine) { _, line in
                guard player.isPlayingAll, followPlayback, let line else { return }
                scroll(to: line, proxy: proxy)
            }
            .onChange(of: player.isPlayingAll) { _, playing in
                if playing { followPlayback = true }
            }
            .overlay(alignment: .bottom) {
                if player.isPlayingAll && !followPlayback {
                    Button {
                        followPlayback = true
                        if let line = player.currentLine { scroll(to: line, proxy: proxy) }
                    } label: {
                        Label("Follow along", systemImage: "arrow.down.to.line")
                            .font(.footnote.weight(.semibold))
                            .foregroundColor(.primary)
                            .padding(.horizontal, 16)
                            .padding(.vertical, 10)
                            .glassEffect(.regular, in: Capsule())
                    }
                    .buttonStyle(.pressable)
                    .tapSound(.press)
                    .padding(.bottom, 96)
                    .transition(.move(edge: .bottom).combined(with: .opacity))
                }
            }
            .animation(.bouncy(duration: 0.35), value: followPlayback)
        }
        .navigationTitle(item.title)
        .navigationBarTitleDisplayMode(.inline)
        .onAppear { player.load(item) }
        .onDisappear { player.stop() }
    }

    private func lineID(_ index: Int) -> String {
        "line-\(index)"
    }

    /// Keeps the speaking bubble a little above the middle, so the next line is visible below it.
    private func scroll(to line: Int, proxy: ScrollViewProxy) {
        withAnimation(.smooth(duration: 0.5)) {
            proxy.scrollTo(lineID(line), anchor: UnitPoint(x: 0.5, y: 0.4))
        }
    }

    private var heroSection: some View {
        VStack(spacing: 10) {
            Text(item.title)
                .font(.title2.weight(.semibold))
                .foregroundColor(.primary)
                .multilineTextAlignment(.center)

            if let titleJapanese = item.titleJapanese {
                Text(titleJapanese)
                    .font(.subheadline)
                    .foregroundColor(.secondary)
            }

            HStack(spacing: 8) {
                filledChip(item.situation)
                borderChip(level)
            }

            Button {
                withAnimation(.snappy(duration: 0.25)) {
                    learned.toggle(learnedID)
                    SoundEffects.play(learned.isLearned(learnedID) ? .learned : .tap)
                }
            } label: {
                LearnedCheckIcon(isLearned: isLearned)
            }
            .buttonStyle(.plain)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 8)
    }

    private var controls: some View {
        VStack(spacing: 12) {
            Button {
                if player.isPlayingAll {
                    player.stop()
                } else {
                    player.playAll()
                }
            } label: {
                HStack(spacing: 8) {
                    Image(systemName: player.isPlayingAll ? "stop.fill" : "play.fill")
                        .contentTransition(.symbolEffect(.replace))
                    Text(player.isPlayingAll ? "Stop" : "Play conversation")
                }
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(Color(.systemBackground))
                .frame(maxWidth: .infinity)
                .padding(.vertical, 12)
                .background(Color.primary, in: Capsule())
            }
            .buttonStyle(.pressable)
            .tapSound(.press)

            HStack(spacing: 8) {
                togglePill("Reading", isOn: $showReading)
                togglePill("Translation", isOn: $showTranslation)
                Spacer()
                Text("Tap a line to hear it")
                    .font(.caption)
                    .foregroundColor(.secondary)
            }
        }
    }

    private func bubble(_ line: ConversationLine, index: Int) -> some View {
        let isRight = (item.speakers.firstIndex(of: line.speaker) ?? 0) % 2 == 1
        let isSpeaking = player.currentLine == index

        return HStack(alignment: .top, spacing: 8) {
            if isRight { Spacer(minLength: 40) } else { avatar(line.speaker, isSpeaking: isSpeaking) }

            VStack(alignment: isRight ? .trailing : .leading, spacing: 4) {
                Text(line.speaker)
                    .font(.caption2.weight(.medium))
                    .foregroundColor(.secondary)

                Button {
                    player.playLine(index)
                } label: {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(line.kanji)
                            .font(.body.weight(.medium))
                            .foregroundColor(.primary)

                        if showReading {
                            if line.hiragana != line.kanji {
                                Text(line.hiragana)
                                    .font(.caption)
                                    .foregroundColor(.secondary)
                            }
                            Text(line.romaji)
                                .font(.caption)
                                .italic()
                                .foregroundColor(.secondary)
                        }

                        if showTranslation {
                            Text(line.english)
                                .font(.footnote)
                                .foregroundColor(.primary.opacity(0.8))
                                .padding(.top, 2)
                        }
                    }
                    .multilineTextAlignment(.leading)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 10)
                    .background(
                        isRight ? Color.primary.opacity(0.08) : Color.clear,
                        in: RoundedRectangle(cornerRadius: 14)
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: 14)
                            .stroke(
                                Color.primary.opacity(isSpeaking ? 0.8 : 0.2),
                                lineWidth: isSpeaking ? 1.5 : 1
                            )
                    )
                    .scaleEffect(isSpeaking ? 1.02 : 1)
                    .animation(.bouncy(duration: 0.35), value: isSpeaking)
                }
                .buttonStyle(.pressable)
            }

            if isRight { avatar(line.speaker, isSpeaking: isSpeaking) } else { Spacer(minLength: 40) }
        }
        .animation(.snappy(duration: 0.25), value: showReading)
        .animation(.snappy(duration: 0.25), value: showTranslation)
    }

    private func avatar(_ speaker: String, isSpeaking: Bool) -> some View {
        Text(String(speaker.prefix(1)))
            .font(.footnote.weight(.semibold))
            .foregroundColor(.primary)
            .frame(width: 32, height: 32)
            .overlay(Circle().stroke(Color.primary.opacity(isSpeaking ? 0.8 : 0.2), lineWidth: 1))
            .padding(.top, 18)
            .scaleEffect(isSpeaking ? 1.12 : 1)
            .animation(.bouncy(duration: 0.35), value: isSpeaking)
    }

    private func notesSection(_ notes: String) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Notes")
                .font(.subheadline.weight(.medium))
                .foregroundColor(.primary)

            Text(notes)
                .font(.body)
                .foregroundColor(.primary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding()
        .overlay(
            RoundedRectangle(cornerRadius: 6)
                .stroke(Color.primary.opacity(0.2), lineWidth: 1)
        )
    }

    private func togglePill(_ title: String, isOn: Binding<Bool>) -> some View {
        Button {
            isOn.wrappedValue.toggle()
            SoundEffects.play(isOn.wrappedValue ? .toggleOn : .toggleOff)
        } label: {
            Text(title)
                .font(.caption.weight(.medium))
                .foregroundStyle(isOn.wrappedValue ? Color(.systemBackground) : Color.secondary)
                .padding(.horizontal, 10)
                .padding(.vertical, 5)
                .background(isOn.wrappedValue ? Color.primary : Color.clear, in: Capsule())
                .overlay(Capsule().stroke(Color.primary.opacity(0.2), lineWidth: 1))
        }
        .buttonStyle(.plain)
        .sensoryFeedback(.selection, trigger: isOn.wrappedValue)
    }

    private func filledChip(_ text: String) -> some View {
        Text(text)
            .font(.caption2.weight(.medium))
            .foregroundColor(.secondary)
            .padding(.horizontal, 8)
            .padding(.vertical, 3)
            .background(Color.primary.opacity(0.08), in: Capsule())
    }

    private func borderChip(_ text: String) -> some View {
        Text(text)
            .font(.caption2.weight(.medium))
            .foregroundColor(.secondary)
            .padding(.horizontal, 8)
            .padding(.vertical, 3)
            .overlay(
                Capsule()
                    .stroke(Color.primary.opacity(0.2), lineWidth: 1)
            )
    }
}
