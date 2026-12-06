import SwiftData
import SwiftUI

/// Ask in plain language. Every answer cites the items it came from, shows
/// the matched text and says it ran on this device.
struct AskView: View {
    @Environment(Router.self) private var router
    @Environment(\.horizontalSizeClass) private var sizeClass
    @Query(sort: \Item.createdAt, order: .reverse) private var items: [Item]

    @State private var query = ""
    @State private var matches: [AskEngine.Match] = []
    @State private var answer: AskEngine.Answer?
    @State private var isAnswering = false
    @State private var answeredFor = ""
    /// The search field is active (focused, keyboard up).
    @State private var searching = false
    /// The search field has the keyboard.
    @FocusState private var fieldFocused: Bool

    /// Questions about things actually saved here.
    private var examples: [String] { AskSuggestions.questions(from: items) }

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
                    let current = matches.filter { !$0.item.isArchived }
                    let archived = matches.filter(\.item.isArchived)
                    if !current.isEmpty || archived.isEmpty {
                        Section(current.isEmpty ? "No matches" : "Matches") {
                            ForEach(current) { matchRow($0) }
                        }
                    }
                    if !archived.isEmpty {
                        Section {
                            ForEach(archived) { matchRow($0) }
                        } header: {
                            Label("Archived", systemImage: "archivebox")
                        } footer: {
                            Text("These have expired or were archived. They're kept in case you need them.")
                        }
                    }
                }
            }
            .scrollContentBackground(.hidden)
            .background(Palette.ground)
            .navigationTitle("Ask")
            .searchable(text: $query, isPresented: $searching, placement: searchPlacement, prompt: "Ask your vault")
            .searchFocused($fieldFocused)
            .onSubmit(of: .search) { submit() }
            .scrollDismissesKeyboard(.immediately)
            .onChange(of: searching) { _, active in
                if !active { hideKeyboard() }
            }
            .onChange(of: fieldFocused) { _, focused in
                // The close (X) button, submitting or scrolling only take
                // focus away; on a narrow screen, while the search stays
                // presented, the system focuses the field again and the
                // keyboard never leaves, so end the presentation too. On a
                // wide screen ending it would blank the field, so the question
                // you asked would no longer show; there the keyboard stays
                // away without it.
                if !focused {
                    if sizeClass == .compact { searching = false }
                    hideKeyboard()
                }
            }
            .onChange(of: query) { old, new in
                // The clear button empties the field in one step and leaves the
                // keyboard over the tab bar. Treat it as done searching.
                if new.isEmpty && old.count > 1 { searching = false }
            }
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

    private func matchRow(_ match: AskEngine.Match) -> some View {
        NavigationLink(value: match.item) {
            ItemRow(item: match.item, snippet: match.snippet, terms: AskEngine.terms(for: query),
                    showsCollection: true)
        }
    }

    /// On a narrow screen (iPhone, folded Duo) the default drawer hides until
    /// you pull down; Ask is the whole point of this tab, so keep it showing.
    private var searchPlacement: SearchFieldPlacement {
        sizeClass == .compact ? .navigationBarDrawer(displayMode: .always) : .automatic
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
                            if source.item.isArchived {
                                Text("Archived")
                                    .font(.caption.weight(.semibold))
                                    .foregroundStyle(Palette.time)
                            }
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
        hideKeyboard()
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

/// Puts the keyboard away without leaving the search, so the answer and the
/// tab bar are in view.
@MainActor
func hideKeyboard() {
    UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)
    for scene in UIApplication.shared.connectedScenes {
        (scene as? UIWindowScene)?.windows.forEach { $0.endEditing(true) }
    }
}
