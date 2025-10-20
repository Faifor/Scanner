
import CoreData

final class CoreDataStore {
    static let shared = CoreDataStore(container: PersistenceController.shared.container)

    let container: NSPersistentContainer
    var context: NSManagedObjectContext { container.viewContext }

    init(container: NSPersistentContainer) {
        self.container = container
        context.automaticallyMergesChangesFromParent = true
        context.mergePolicy = NSMergeByPropertyObjectTrumpMergePolicy
    }

    func fetchCode(rawValue: String, type: String) throws -> ScannedCode? {
        let req: NSFetchRequest<ScannedCode> = ScannedCode.fetchRequest()
        req.fetchLimit = 1
        req.predicate = NSPredicate(format: "rawValue == %@ AND type == %@", rawValue, type)
        return try context.fetch(req).first
    }

    func save() throws {
        if context.hasChanges { try context.save() }
    }
}

