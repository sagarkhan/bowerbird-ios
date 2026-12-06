import SwiftData
import SwiftUI

/// Ask in plain language. Every answer cites the items it came from, shows
/// the matched text and says it ran on this device.
struct AskView: View {
    @Environment(Router.self) private var router
    @Query(sort: \Item.createdAt, order: .reverse) private var items: [Item]

    @State private var query = ""
    @State private var matches: [AskEngine.Match] = []
    @State private var answer: AskEngine.Answer?
    @State private var isAnswering = false
    @State private var answeredFor = ""

    private let examples = ["Where's my passport?", "When does my warranty end?", "Wi-Fi password",
                            "Where did I park?", "Receipts from last month", "That pasta recipe"]

    var body: some View {
        NavigationStack {
            List {
                if query.trimmingCharacters(in: .whitespaces).isEmpty {
                    Section("Try asking") {
                        ForEach(examples, id: \.self) { example in
                            Button {
                                query = example
                                submit()
                            } label: {
                                Label(example, systemImage: "text.magnifyingglass")
                                    .foregroundStyle(Palette.text)
                            }
                        }
                    }
                } else {
                    if isAnswering || answer != nil {
                        Section { answerCard }
                            .listRowInsets(EdgeInsets(top: 8, leading: 16, bottom: 8, trailing: 16))
                            .listRowBackground(Palette.aiSoft)
                    }
                    Section(matches.isEmpty ? "No matches" : "Matches") {
                        ForEach(matches) { match in
                            NavigationLink(value: match.item) {
                                ItemRow(item: match.item, snippet: match.snippet, terms: AskEngine.terms(for: query))
                            }
                        }
                    }
                }
            }
            .scrollContentBackground(.hidden)
            .background(Palette.ground)
            .navigationTitle("Ask")
            .searchable(text: $query, placement: .automatic, prompt: "Ask your vault")
            .onSubmit(of: .search) { submit() }
            .task(id: query) {
                if answeredFor != query {
                    answer = nil
                    isAnswering = false
                }
                try? await Task.sleep(for: .milliseconds(180))
                matches = AskEngine.search(query, in: items)
            }
            .onAppear(perform: takeRoutedQuery)
            .onChange(of: router.askQuery) { _, _ in takeRoutedQuery() }
            .navigationDestination(for: Item.self) { ItemDetailView(item: $0) }
        }
    }

    private var answerCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("Answer").font(.subheadline.weight(.semibold)).foregroundStyle(Palette.aiMark)
                Spacer()
                OnDeviceBadge()
            }
            if isAnswering {
                ProgressView().tint(Palette.ai)
            } else if let answer {
                Text(answer.text).font(.body)
                ForEach(Array(answer.sources.enumerated()), id: \.offset) { index, source in
                    NavigationLink(value: source.item) {
                        HStack(spacing: 8) {
                            Text("\(index + 1)")
                                .font(.caption.weight(.bold))
                                .foregroundStyle(Palette.onTint)
                                .frame(width: 20, height: 20)
                                .background(Palette.ai, in: Circle())
                            Text(source.item.displayTitle).font(.subheadline.weight(.semibold))
                            Spacer()
                        }
                    }
                    .accessibilityLabel("Source \(index + 1): \(source.item.displayTitle)")
                }
            }
        }
        .padding(.vertical, 6)
    }

    private func takeRoutedQuery() {
        guard !router.askQuery.isEmpty else { return }
        query = router.askQuery
        router.askQuery = ""
        submit()
    }

    private func submit() {
        let question = query
        guard !question.trimmingCharacters(in: .whitespaces).isEmpty else { return }
        matches = AskEngine.search(question, in: items)
        answeredFor = question
        isAnswering = true
        Task {
            let result = await AskEngine.answer(question, matches: matches)
            guard question == query else { return }
            answer = result
            isAnswering = false
        }
    }
}
