import SwiftData
import SwiftUI

/// A vault for previews, for trying the app in the simulator and for store
/// screenshots. Photos get drawn thumbnails so lists look like a real vault.
@MainActor
enum SampleData {
    static func load(into context: ModelContext) {
        let receipts = VaultCollection.findOrCreate(named: "Receipts", in: context)
        let warranties = VaultCollection.findOrCreate(named: "Warranties", in: context)
        let ids = VaultCollection.findOrCreate(named: "IDs and docs", in: context)
        let travel = VaultCollection.findOrCreate(named: "Travel", in: context)
        let recipes = VaultCollection.findOrCreate(named: "Recipes", in: context)
        let home = VaultCollection.findOrCreate(named: "Home", in: context)
        let calendar = Calendar.current
        let now = Date()
        func ago(days: Int, hours: Int = 0) -> Date {
            calendar.date(byAdding: .hour, value: -(days * 24 + hours), to: now)!
        }
        func add(_ item: Item, _ created: Date, inbox: Bool = false) {
            item.createdAt = created
            item.updatedAt = created
            item.isInInbox = inbox
            item.processedVersion = Processor.version
            context.insert(item)
        }

        // Kept items

        let headphones = Item(kind: .photo, title: "Wireless headphones")
        headphones.summary = "Receipt from Northgate Electronics for wireless headphones, 129.00. Returns within 30 days."
        headphones.extractedText = "NORTHGATE ELECTRONICS\nWIRELESS HEADPHONES 1 x 129.00\nTOTAL 129.00\nCARD **** 4821\nRETURNS ACCEPTED WITHIN 30 DAYS WITH RECEIPT"
        headphones.collection = receipts
        headphones.tags = ["receipt", "electronics"]
        headphones.thumbnailData = receiptImage(store: "NORTHGATE", lines: ["Wireless headphones", "Sales tax"], total: "129.00")
        add(headphones, ago(days: 24, hours: 3))
        let returnBy = calendar.date(byAdding: .day, value: 6, to: now)!
        let r1 = Reminder(title: "Return headphones", dueDate: calendar.date(byAdding: .day, value: -3, to: returnBy)!,
                          eventDate: returnBy, eventLabel: "Return by", confirmed: true)
        r1.item = headphones
        context.insert(r1)

        let purifier = Item(kind: .photo, title: "Air purifier warranty")
        purifier.summary = "Warranty card for the AirPure 300, serial AP3-7719-2204, valid 24 months from purchase."
        purifier.extractedText = "WARRANTY CARD\nModel: AirPure 300\nS/N: AP3-7719-2204\nValid 24 months from purchase."
        purifier.collection = warranties
        purifier.thumbnailData = cardImage(background: 0x2E5E8C, title: "WARRANTY", subtitle: "AirPure 300", mark: 0xF4F2EE)
        add(purifier, ago(days: 40))
        let r4 = Reminder(title: "Air purifier warranty ends", dueDate: calendar.date(byAdding: .day, value: 330, to: now)!,
                          eventDate: calendar.date(byAdding: .day, value: 360, to: now)!, eventLabel: "Warranty ends", confirmed: true)
        r4.item = purifier
        context.insert(r4)

        let passport = Item(kind: .document, title: "Passport")
        passport.note = "Kept in the blue folder, top drawer of the desk."
        passport.extractedText = "PASSPORT Date of expiry 18 JUN 2029"
        passport.collection = ids
        passport.isSensitive = true
        add(passport, ago(days: 60))

        let wifi = Item(kind: .note, title: "Cabin Wi-Fi")
        wifi.note = "Network: Pinewood-5G\nPassword: maple-lantern-42\nRouter is behind the bookshelf."
        wifi.collection = home
        add(wifi, ago(days: 9, hours: 5))

        let insurance = Item(kind: .note, title: "Car insurance")
        insurance.note = "Northside policy NS-448120. Renews automatically unless cancelled. Roadside help: 0800 555 0199."
        insurance.summary = "Northside car insurance, policy NS-448120, renews automatically."
        add(insurance, ago(days: 14))
        let r2 = Reminder(title: "Car insurance renews", dueDate: calendar.date(byAdding: .day, value: 20, to: now)!,
                          eventDate: calendar.date(byAdding: .day, value: 27, to: now)!, eventLabel: "Renews", confirmed: true)
        r2.item = insurance
        context.insert(r2)

        let gym = Item(kind: .document, title: "Gym membership card")
        gym.extractedText = "CITY GYM MEMBER CARD Valid until \(calendar.date(byAdding: .day, value: 34, to: now)!.formatted(date: .long, time: .omitted))"
        gym.collection = ids
        add(gym, ago(days: 300))
        let gymEnds = calendar.date(byAdding: .day, value: 34, to: now)!
        let r3 = Reminder(title: "Gym membership expires", dueDate: calendar.date(byAdding: .day, value: -7, to: gymEnds)!,
                          eventDate: gymEnds, eventLabel: "Expires", confirmed: true)
        r3.item = gym
        context.insert(r3)

        let flight = Item(kind: .document, title: "Flight to Lisbon")
        flight.summary = "Boarding pass, flight TP 1337 to Lisbon, seat 14A, gate closes 40 minutes before departure."
        flight.extractedText = "BOARDING PASS\nTP 1337 LHR to LIS\nSeat 14A Group 2\nGate closes 40 minutes before departure"
        flight.collection = travel
        flight.thumbnailData = cardImage(background: 0x0E6B5C, title: "BOARDING", subtitle: "LHR to LIS  14A", mark: 0xF2AE5B)
        add(flight, ago(days: 2, hours: 4))
        let departs = calendar.date(byAdding: .day, value: 11, to: now)!
        let r5 = Reminder(title: "Flight to Lisbon", dueDate: calendar.date(byAdding: .day, value: -1, to: departs)!,
                          eventDate: departs, eventLabel: "Departs", confirmed: true)
        r5.item = flight
        context.insert(r5)

        let pasta = Item(kind: .link, title: "Lemon ricotta pasta", url: "https://www.example.com/recipes/lemon-ricotta-pasta")
        pasta.siteName = "Weeknight Kitchen"
        pasta.summary = "20-minute pasta with lemon zest, ricotta, peas and basil. Serves 2."
        pasta.collection = recipes
        pasta.thumbnailData = bowlImage(base: 0xF2E3B3, accents: [0x8BBF5A, 0xF6F1E3, 0xE9C46A])
        add(pasta, ago(days: 5))

        let lease = Item(kind: .document, title: "Flat lease")
        lease.summary = "Tenancy agreement for 12 Elm Road. Rent due on the 1st, two months' notice to leave."
        lease.extractedText = "TENANCY AGREEMENT 12 Elm Road. Rent payable monthly on the 1st. Either party may end with two months' notice."
        lease.collection = home
        add(lease, ago(days: 120))

        let boiler = Item(kind: .photo, title: "Boiler service sticker")
        boiler.summary = "Boiler last serviced in March by HeatRight, next service due in March."
        boiler.extractedText = "HEATRIGHT SERVICE\nLast service 14 MAR\nNext due MAR"
        boiler.collection = home
        boiler.thumbnailData = cardImage(background: 0xF2AE5B, title: "SERVICED", subtitle: "HeatRight", mark: 0x1A1917)
        add(boiler, ago(days: 30))

        // New saves waiting in the Inbox

        let parking = Item(kind: .photo, title: "Parking, City Mall")
        parking.summary = "Parking spot on level 3, bay B12, City Mall car park."
        parking.extractedText = "L3 B12 City Mall car park"
        parking.suggestedCollection = "Travel"
        parking.thumbnailData = parkingImage()
        add(parking, ago(days: 0, hours: 1), inbox: true)

        let groceries = Item(kind: .photo, title: "Groceries, Fresh Market")
        groceries.summary = "Receipt from Fresh Market, 46.20, paid by card."
        groceries.extractedText = "FRESH MARKET\nAVOCADOS 3.40\nSOURDOUGH 4.10\nOLIVE OIL 9.80\nTOTAL 46.20"
        groceries.suggestedCollection = "Receipts"
        groceries.thumbnailData = receiptImage(store: "FRESH MARKET", lines: ["Avocados", "Sourdough", "Olive oil"], total: "46.20")
        add(groceries, ago(days: 0, hours: 3), inbox: true)

        try? context.save()
    }

    // MARK: - Drawn thumbnails

    private static let side: CGFloat = 480

    private static func draw(_ body: @escaping (CGContext, CGRect) -> Void) -> Data? {
        #if os(iOS)
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        let renderer = UIGraphicsImageRenderer(size: CGSize(width: side, height: side), format: format)
        return renderer.jpegData(withCompressionQuality: 0.85) { ctx in
            body(ctx.cgContext, CGRect(x: 0, y: 0, width: side, height: side))
        }
        #else
        let image = NSImage(size: NSSize(width: side, height: side), flipped: true) { rect in
            guard let cg = NSGraphicsContext.current?.cgContext else { return false }
            body(cg, rect)
            return true
        }
        return image.jpegData(compressionQuality: 0.85)
        #endif
    }

    private static func color(_ hex: UInt32) -> CGColor { PlatformColor(hex: hex).cgColor }

    private static func text(_ string: String, at point: CGPoint, size: CGFloat, weight: PlatformFont.Weight = .regular,
                             color hex: UInt32, mono: Bool = false) {
        let font = mono ? PlatformFont.monospacedSystemFont(ofSize: size, weight: weight)
                        : PlatformFont.systemFont(ofSize: size, weight: weight)
        (string as NSString).draw(at: point, withAttributes: [.font: font, .foregroundColor: PlatformColor(hex: hex)])
    }

    /// A paper receipt lying on a wooden table.
    private static func receiptImage(store: String, lines: [String], total: String) -> Data? {
        draw { cg, rect in
            cg.setFillColor(color(0x8A6A4F)); cg.fill(rect)
            cg.setFillColor(color(0x7C5E45))
            for y in stride(from: 0, to: side, by: 36) { cg.fill(CGRect(x: 0, y: y, width: side, height: 3)) }
            let paper = CGRect(x: 110, y: 30, width: 260, height: 420)
            cg.setShadow(offset: CGSize(width: 0, height: 8), blur: 18, color: color(0x3A2A1C))
            cg.setFillColor(color(0xFBF9F4)); cg.fill(paper)
            cg.setShadow(offset: .zero, blur: 0, color: nil)
            text(store, at: CGPoint(x: 130, y: 52), size: 24, weight: .bold, color: 0x1A1917, mono: true)
            var y: CGFloat = 108
            for line in lines {
                text(line.uppercased(), at: CGPoint(x: 130, y: y), size: 15, color: 0x3A3A3A, mono: true)
                y += 30
            }
            cg.setFillColor(color(0x9A9A9A)); cg.fill(CGRect(x: 130, y: y + 8, width: 220, height: 2))
            text("TOTAL", at: CGPoint(x: 130, y: y + 24), size: 20, weight: .bold, color: 0x1A1917, mono: true)
            text(total, at: CGPoint(x: 268, y: y + 24), size: 20, weight: .bold, color: 0x1A1917, mono: true)
            cg.setFillColor(color(0x1A1917))
            for (i, w) in [3, 1, 2, 1, 3, 2, 1, 1, 3, 1, 2, 3, 1, 2, 1, 3, 2, 1, 2, 1].enumerated() {
                cg.fill(CGRect(x: 140 + CGFloat(i) * 10, y: 380, width: CGFloat(w) * 2, height: 46))
            }
        }
    }

    /// A printed card (warranty, boarding pass, service sticker).
    private static func cardImage(background: UInt32, title: String, subtitle: String, mark: UInt32) -> Data? {
        draw { cg, rect in
            cg.setFillColor(color(0xD9D4CA)); cg.fill(rect)
            let card = CGRect(x: 50, y: 110, width: 380, height: 250)
            let path = CGPath(roundedRect: card, cornerWidth: 24, cornerHeight: 24, transform: nil)
            cg.setShadow(offset: CGSize(width: 0, height: 10), blur: 24, color: color(0x8C8578))
            cg.setFillColor(color(background)); cg.addPath(path); cg.fillPath()
            cg.setShadow(offset: .zero, blur: 0, color: nil)
            text(title, at: CGPoint(x: 82, y: 146), size: 38, weight: .heavy, color: mark)
            text(subtitle, at: CGPoint(x: 82, y: 200), size: 24, weight: .medium, color: mark)
            cg.setFillColor(color(mark))
            cg.fill(CGRect(x: 82, y: 300, width: 150, height: 6))
            cg.fill(CGRect(x: 82, y: 318, width: 100, height: 6))
            cg.fillEllipse(in: CGRect(x: 330, y: 270, width: 64, height: 64))
        }
    }

    /// A painted bay marker on a car park pillar.
    private static func parkingImage() -> Data? {
        draw { cg, rect in
            cg.setFillColor(color(0x9AA0A6)); cg.fill(rect)
            cg.setFillColor(color(0x878D93)); cg.fill(CGRect(x: 0, y: 360, width: side, height: 120))
            cg.setFillColor(color(0xF2C200))
            for x in stride(from: -40, to: side, by: 80) {
                cg.move(to: CGPoint(x: x, y: 480)); cg.addLine(to: CGPoint(x: x + 40, y: 480))
                cg.addLine(to: CGPoint(x: x + 80, y: 360)); cg.addLine(to: CGPoint(x: x + 40, y: 360)); cg.fillPath()
            }
            let sign = CGRect(x: 110, y: 60, width: 260, height: 250)
            cg.setFillColor(color(0x1F5FA8)); cg.fill(sign)
            text("L3", at: CGPoint(x: 150, y: 70), size: 96, weight: .heavy, color: 0xFFFFFF)
            text("B12", at: CGPoint(x: 140, y: 180), size: 86, weight: .heavy, color: 0xF2C200)
        }
    }

    /// A bowl of food seen from above.
    private static func bowlImage(base: UInt32, accents: [UInt32]) -> Data? {
        draw { cg, rect in
            cg.setFillColor(color(0x2F3A3F)); cg.fill(rect)
            cg.setFillColor(color(0xF4F2EE)); cg.fillEllipse(in: CGRect(x: 50, y: 50, width: 380, height: 380))
            cg.setFillColor(color(base)); cg.fillEllipse(in: CGRect(x: 90, y: 90, width: 300, height: 300))
            let spots: [(CGFloat, CGFloat, CGFloat)] = [(150, 150, 34), (250, 130, 26), (300, 220, 30), (170, 260, 28),
                                                        (240, 300, 24), (320, 300, 20), (200, 200, 22), (130, 210, 18)]
            for (i, spot) in spots.enumerated() {
                cg.setFillColor(color(accents[i % accents.count]))
                cg.fillEllipse(in: CGRect(x: spot.0, y: spot.1, width: spot.2, height: spot.2))
            }
        }
    }
}

extension SampleData {
    static var previewContainer: ModelContainer {
        let container = ModelStore.inMemory()
        load(into: container.mainContext)
        return container
    }
}
