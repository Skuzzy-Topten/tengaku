import SwiftUI

/// Graded reading passages, filtered by level and topic.
struct ReadingView: View {
    @Namespace private var cardZoom
    @EnvironmentObject private var learned: LearnedStore

    @AppStorage("selectedReadingLevel") private var level = "N5"
    @State private var topic = "All"
    @State private var passages: [ReadingPassage] = []

    private let levels = ["N5", "N4", "N3", "N2", "N1"]

    private var topics: [String] {
        var seen = Set<String>()
        return ["All"] + passages.map(\.topic).filter { seen.insert($0).inserted }
    }

    private var shown: [ReadingPassage] {
        topic == "All" ? passages : passages.filter { $0.topic == topic }
    }

    private var doneCount: Int {
        passages.filter { learned.isLearned("reading-\($0.id)") }.count
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            VStack(spacing: 12) {
                HStack {
                    Text("Level")
                    Spacer()
                    Picker("Level", selection: $level) {
                        ForEach(levels, id: \.self) { Text($0).tag($0) }
                    }
                    .pickerStyle(.menu)
                    .selectSound(on: level)
                }
                Divider()
                HStack {
                    Text("Topic")
                    Spacer()
                    Picker("Topic", selection: $topic) {
                        ForEach(topics, id: \.self) { Text($0).tag($0) }
                    }
                    .pickerStyle(.menu)
                    .selectSound(on: topic)
                }
            }
            .font(.body)
            .foregroundColor(.primary)
            .padding(.horizontal, 14)
            .padding(.vertical, 10)
            .overlay(RoundedRectangle(cornerRadius: 6).stroke(Color.primary.opacity(0.2), lineWidth: 1))

            if passages.isEmpty {
                Spacer()
                Text("No reading passages for \(level) yet.")
                    .font(.subheadline)
                    .foregroundColor(.secondary)
                    .frame(maxWidth: .infinity)
                Spacer()
            } else {
                HStack {
                    Text("\(shown.count) passages")
                    Spacer()
                    Text("\(doneCount) of \(passages.count) done")
                        .contentTransition(.numericText(value: Double(doneCount)))
                }
                .font(.footnote)
                .foregroundColor(.secondary)

                ScrollView {
                    LazyVStack(spacing: 12) {
                        ForEach(shown) { passage in
                            NavigationLink {
                                ReadingPassageView(passage: passage, level: level)
                                    .navigationTransition(.zoom(sourceID: passage.id, in: cardZoom))
                            } label: {
                                card(passage)
                            }
                            .buttonStyle(.pressable)
                            .tapSound(.press)
                            .matchedTransitionSource(id: passage.id, in: cardZoom)
                            .cardScrollTransition()
                        }
                    }
                    .padding(.bottom, 90)
                }
                .scrollEdgeEffectHidden(true, for: .bottom)
            }
        }
        .padding([.top, .horizontal])
        .navigationTitle("Reading")
        .navigationBarTitleDisplayMode(.inline)
        .task(id: level) {
            passages = ReadingLoader.load(level: level)
            topic = "All"
        }
    }

    private func card(_ passage: ReadingPassage) -> some View {
        let done = learned.isLearned("reading-\(passage.id)")
        return VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text(passage.topic)
                    .font(.caption2.weight(.medium))
                    .foregroundColor(.secondary)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 3)
                    .background(Color.primary.opacity(0.08), in: Capsule())
                Spacer()
                if done {
                    Image(systemName: "checkmark.circle.fill")
                        .foregroundStyle(Color.green)
                        .transition(.scale.combined(with: .opacity))
                }
            }

            if let titleJapanese = passage.titleJapanese {
                Text(titleJapanese)
                    .font(.title3.weight(.semibold))
                    .foregroundColor(.primary)
            }
            Text(passage.title)
                .font(titleFont(passage))
                .foregroundColor(passage.titleJapanese == nil ? .primary : .secondary)

            if let first = passage.sentences.first {
                Text(first.text)
                    .font(.footnote)
                    .foregroundColor(.secondary)
                    .lineLimit(1)
            }

            HStack(spacing: 6) {
                Image(systemName: "text.book.closed")
                Text("\(passage.characterCount) characters · \(passage.questions.count) questions")
            }
            .font(.caption)
            .foregroundColor(.secondary)
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .contentShape(Rectangle())
        .overlay(RoundedRectangle(cornerRadius: 6).stroke(Color.primary.opacity(0.2), lineWidth: 1))
        .animation(.bouncy, value: done)
    }

    private func titleFont(_ passage: ReadingPassage) -> Font {
        passage.titleJapanese == nil ? .title3.weight(.semibold) : .subheadline
    }
}

#Preview {
    NavigationStack {
        ReadingView()
            .environmentObject(LearnedStore())
            .environmentObject(BookmarkStore())
    }
}
