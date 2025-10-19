
import Foundation
import CoreData
import Combine

final class CodesListViewModel: ObservableObject {
    @Published var search = ""
    @Published private(set) var predicate: NSPredicate?

    let store: CoreDataStore
    private var cancellables = Set<AnyCancellable>()

    init(store: CoreDataStore = .shared) {
        self.store = store

        $search
            .debounce(for: .milliseconds(250), scheduler: RunLoop.main)
            .removeDuplicates()
            .map { [weak self] text in self?.makePredicate(for: text) }
            .assign(to: &$predicate)
    }

    func delete(_ code: ScannedCode) {
        store.context.delete(code)
        do {
            try store.save()
        } catch {
            print("Failed to save after delete:", error)
        }
    }

    var sortDescriptors: [NSSortDescriptor] {
        [NSSortDescriptor(key: "date", ascending: false)]
    }

    private func makePredicate(for search: String) -> NSPredicate? {
        guard !search.isEmpty else { return nil }
        let keys = ["displayName", "rawValue", "productName"]
        let subs = keys.map { NSPredicate(format: "%K CONTAINS[cd] %@", $0, search) }
        return NSCompoundPredicate(orPredicateWithSubpredicates: subs)
    }
}
