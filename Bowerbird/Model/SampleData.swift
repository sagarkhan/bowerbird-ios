import SwiftData
import SwiftUI

/// A small vault for previews and for trying the app in the simulator.
@MainActor
enum SampleData {
    static func load(into context: ModelContext) {
        let receipts = VaultCollection.findOrCreate(named: "Receipts", in: context)
        let warranties = VaultCollection.findOrCreate(named: "Warranties", in: context)
        let ids = VaultCollection.findOrCreate(named: "IDs and docs", in: context)
        let calendar = Calendar.current
        let now = Date()

        let headphones = Item(kind: .photo, title: "Wireless headphones")
        headphones.extractedText = "ELECTRONICS STORE 12/11/2026 WIRELESS HEADPHONES 1 x 129.00 TOTAL 129.00 RETURNS ACCEPTED WITHIN 30 DAYS WITH RECEIPT"
        headphones.collection = receipts
        headphones.tags = ["receipt", "electronics"]
        headphones.isInInbox = false
        headphones.processedVersion = Processor.version
        headphones.thumbnailData = swatch(0xE9E4DA)
        context.insert(headphones)
        let returnBy = calendar.date(byAdding: .day, value: 6, to: now)!
        let r1 = Reminder(title: "Return headphones", dueDate: calendar.date(byAdding: .day, value: -3, to: returnBy)!,
                          eventDate: returnBy, eventLabel: "Return by", confirmed: true)
        r1.item = headphones
        context.insert(r1)

        let purifier = Item(kind: .photo, title: "Air purifier warranty")
        purifier.extractedText = "WARRANTY CARD Model: AirPurifier 300 S/N: AP3-7719-2204 Valid 24 months from purchase."
        purifier.collection = warranties
        purifier.isInInbox = false
        purifier.processedVersion = Processor.version
        purifier.thumbnailData = swatch(0xDCD7CC)
        context.insert(purifier)

        let passport = Item(kind: .document, title: "Passport")
        passport.note = "Kept in the blue folder, top drawer of the desk."
        passport.extractedText = "PASSPORT Date of expiry 18 JUN 2029"
        passport.collection = ids
        passport.isSensitive = true
        passport.isInInbox = false
        passport.processedVersion = Processor.version
        context.insert(passport)

        let wifi = Item(kind: .note, title: "Cabin Wi-Fi")
        wifi.note = "Wi-Fi at the cabin: Pinewood-5G, password on the fridge note"
        wifi.isInInbox = false
        wifi.processedVersion = Processor.version
        context.insert(wifi)

        let parking = Item(kind: .photo, title: "Parking, City Mall")
        parking.extractedText = "L3 B12 City Mall car park"
        parking.processedVersion = Processor.version
        parking.thumbnailData = swatch(0xC9D6E6)
        context.insert(parking)

        let link = Item(kind: .link, title: "Crispy chickpea bowl", url: "https://www.youtube.com/shorts/example")
        link.siteName = "YouTube"
        link.suggestedCollection = "Recipes"
        link.processedVersion = Processor.version
        context.insert(link)
        let insurance = Item(kind: .note, title: "Car insurance")
        insurance.note = "Northside policy NS-448120. Renews automatically unless cancelled."
        insurance.isInInbox = false
        insurance.processedVersion = Processor.version
        context.insert(insurance)
        let r2 = Reminder(title: "Car insurance renews", dueDate: calendar.date(byAdding: .day, value: 20, to: now)!,
                          eventDate: calendar.date(byAdding: .day, value: 27, to: now)!, eventLabel: "Renews")
        r2.item = insurance
        context.insert(r2)

        let gym = Item(kind: .document, title: "Gym membership card")
        gym.extractedText = "CITY GYM MEMBER CARD Valid until \(calendar.date(byAdding: .day, value: -12, to: now)!.formatted(date: .long, time: .omitted))"
        gym.collection = ids
        gym.isInInbox = false
        gym.processedVersion = Processor.version
        context.insert(gym)
        let expired = calendar.date(byAdding: .day, value: -12, to: now)!
        let r3 = Reminder(title: "Gym membership expires", dueDate: calendar.date(byAdding: .day, value: -30, to: expired)!,
                          eventDate: expired, eventLabel: "Expires", confirmed: true)
        r3.item = gym
        context.insert(r3)
        try? context.save()
    }

    private static func swatch(_ hex: UInt32) -> Data? {
        #if os(iOS)
        let renderer = UIGraphicsImageRenderer(size: CGSize(width: 120, height: 120))
        return renderer.jpegData(withCompressionQuality: 0.8) { ctx in
            UIColor(hex: hex).setFill()
            ctx.fill(CGRect(x: 0, y: 0, width: 120, height: 120))
        }
        #else
        let image = NSImage(size: NSSize(width: 120, height: 120), flipped: false) { rect in
            NSColor(hex: hex).setFill()
            rect.fill()
            return true
        }
        return image.jpegData(compressionQuality: 0.8)
        #endif
    }

    static var previewContainer: ModelContainer {
        let container = ModelStore.inMemory()
        load(into: container.mainContext)
        return container
    }
}
