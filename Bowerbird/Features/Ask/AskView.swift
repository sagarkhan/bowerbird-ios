import SwiftData
import SwiftUI

/// Ask in plain language. Shows the matching items with the text that
/// matched, found on this device. Waits for a pause in typing before
/// searching, so the field stays quick. Results can be selected and shared
/// together.
struct AskView: View {
    @Environment(Router.self) private var router
    @Environment(\.horizontalSizeClass) private var sizeClass
    @Query(sort: \Item.createdAt, order: .reverse) private var items: [Item]

    @State private var query = ""
    @State private var matches: [AskEngine.Match] = []
    /// The question the results are for, so "No matches" waits for a search.
    @State private var searchedFor = ""
    /// The search field is active (focused, keyboard up).
    @State private var searching = false
    /// The search field has the keyboard.
    @FocusState private var fieldFocused: Bool
    /// Choosing results to share.
    @State private var selecting = false
    @State private var selected = Set<PersistentIdentifier>()

    /// Questions about things actually saved here.
    private var examples: [String] { AskSuggestions.questions(from: items) }

    var body: some View {
        NavigationStack {
            List(selection: $selected) {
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
                    let current = matches.filter { !$0.item.isArchived }
                    let archived = matches.filter(\.item.isArchived)
                    if !current.isEmpty || (archived.isEmpty && searchedFor == query) {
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
            .environment(\.editMode, .constant(selecting ? .active : .inactive))
            .navigationTitle(selecting ? selectionTitle(selected) : "Ask")
            .navigationBarTitleDisplayMode(selecting ? .inline : .automatic)
            .selectAndShare(matches.map(\.item), selecting: $selecting, selected: $selected, selectButton: true)
            .safeAreaInset(edge: .top, spacing: 0) {
                if sizeClass == .compact { questionField }
            }
            .toolbarSearch(sizeClass != .compact, text: $query, isPresented: $searching, focus: $fieldFocused)
            .onSubmit(of: .search) { submit() }
            .scrollDismissesKeyboard(.immediately)
            .onChange(of: searching) { _, active in
                if !active { hideKeyboard() }
            }
            .onChange(of: fieldFocused) { _, focused in
                // Submitting or scrolling takes focus away; make sure the
                // keyboard goes with it. The question stays in the field.
                if !focused {
                    hideKeyboard()
                }
            }
            .onChange(of: query) { old, new in
                // The clear button empties the field in one step and leaves the
                // keyboard over the tab bar. Treat it as done searching.
                if new.isEmpty && old.count > 1 { searching = false }
            }
            .task(id: query) {
                if query.trimmingCharacters(in: .whitespaces).isEmpty {
                    matches = []
                    searchedFor = ""
                    return
                }
                // Debounce: a new keystroke cancels this before it searches.
                do { try await Task.sleep(for: .milliseconds(350)) } catch { return }
                await runSearch(query)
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

    /// The question field on a narrow screen (iPhone, folded Duo). The
    /// system search bar there either keeps the keyboard up after Search or,
    /// when dismissed, blanks the question; this field does neither.
    private var questionField: some View {
        HStack(spacing: 8) {
            Image(systemName: "magnifyingglass")
                .foregroundStyle(Palette.secondary)
                .accessibilityHidden(true)
            TextField("Ask your vault", text: $query)
                .focused($fieldFocused)
                .submitLabel(.search)
                .onSubmit(submit)
            if !query.isEmpty {
                Button {
                    query = ""
                    fieldFocused = false
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .foregroundStyle(Palette.secondary)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Clear question")
            }
        }
        .padding(.horizontal, 14)
        .frame(minHeight: 44)
        .background(Palette.card, in: Capsule())
        .padding(.horizontal, 16)
        .padding(.bottom, 8)
        .background(Palette.ground)
    }

    private func takeRoutedQuery() {
        guard !router.askQuery.isEmpty else { return }
        query = router.askQuery
        router.askQuery = ""
        submit()
    }

    /// Return or a suggestion: search now, without waiting for the pause.
    private func submit() {
        guard !query.trimmingCharacters(in: .whitespaces).isEmpty else { return }
        hideKeyboard()
        Task { await runSearch(query) }
    }

    /// Shows results only if the question hasn't changed meanwhile.
    private func runSearch(_ question: String) async {
        let found = await AskEngine.search(question, in: items)
        guard !Task.isCancelled, question == query else { return }
        matches = found
        searchedFor = question
    }
}

/// Puts the keyboard away without leaving the search, so the results and
/// the tab bar are in view.
@MainActor
func hideKeyboard() {
    UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)
    for scene in UIApplication.shared.connectedScenes {
        (scene as? UIWindowScene)?.windows.forEach { $0.endEditing(true) }
    }
}

private extension View {
    /// The system search field in the toolbar, on wide screens only.
    @ViewBuilder
    func toolbarSearch(_ enabled: Bool, text: Binding<String>, isPresented: Binding<Bool>,
                       focus: FocusState<Bool>.Binding) -> some View {
        if enabled {
            searchable(text: text, isPresented: isPresented, prompt: "Ask your vault")
                .searchFocused(focus)
        } else {
            self
        }
    }
}
