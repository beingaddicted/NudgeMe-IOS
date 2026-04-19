import Foundation

/// Result of parsing a single SMS for NudgeMe.
struct NudgeParsedSMS {
    enum Content {
        case dueItem(category: DueCategory, title: String, amount: Double, dueDate: Date, notes: String)
        case delivery(title: String, trackingNumber: String, carrier: String, notes: String)
    }
    let content: Content
    let rawSMS: String
    let sender: String
}

enum NudgeSMSParser {
    private static func rx(
        _ pattern: String,
        _ opts: NSRegularExpression.Options = [.caseInsensitive]
    ) -> NSRegularExpression {
        // swiftlint:disable:next force_try
        try! NSRegularExpression(pattern: pattern, options: opts)
    }

    // MARK: - Entry point

    static func parse(_ smsText: String, sender: String = "") -> NudgeParsedSMS? {
        let text = smsText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { return nil }

        if let c = tryDelivery(text, sender: sender) {
            return NudgeParsedSMS(content: c, rawSMS: text, sender: sender)
        }
        if let c = tryDueItem(text, sender: sender) {
            return NudgeParsedSMS(content: c, rawSMS: text, sender: sender)
        }
        return nil
    }
}

// MARK: - Delivery parsing

extension NudgeSMSParser {
    // Signal words that indicate a shipment / delivery SMS
    private static let deliveryGate = rx(
        #"(?:shipped|dispatched|out\s+for\s+delivery|in\s+transit|consignment|courier|pickup\s+scheduled|shipment\s+(?:has|is)|tracking\s+(?:id|number|no)\b)"#
    )

    // Ordered from most specific to least; tuple = (regex with capture group 1 = tracking#, inferred carrier)
    private static let awbRules: [(NSRegularExpression, String)] = [
        // India Post EMS format: CC123456789IN
        (rx(#"\b([A-Z]{2}\d{9}[A-Z]{2})\b"#, []), "India Post"),
        // After explicit AWB keyword
        (rx(#"\bAWB\s*(?:No\.?\s*|Number\s*|#\s*)?:?\s*([A-Z0-9]{8,22})\b"#), ""),
        // After tracking keyword
        (rx(#"(?:tracking\s*(?:id|number|no\.?|#)?\s*:?\s*|Track\s+(?:with|at|using)?\s*:?\s*|waybill\s*(?:no\.?\s*|number\s*)?:?\s*)([A-Z0-9]{8,25})\b"#), ""),
        // Shipment ID / consignment no
        (rx(#"(?:shipment|consignment)\s*(?:id|no\.?|number|#)?\s*:?\s*([A-Z0-9]{8,25})\b"#), ""),
        // DTDC letter-prefix pattern
        (rx(#"\b(D\d{9,12})\b"#, []), "DTDC"),
        // Long pure-numeric (Delhivery / Ecom Express)
        (rx(#"(?:No\.?\s*|ID\s*:?\s*|number\s*:?\s*)(\d{12,18})\b"#, [.caseInsensitive]), ""),
        // Generic alphanumeric 10-20 chars with letter prefix
        (rx(#"\b([A-Z]{1,3}\d{8,15})\b"#, []), ""),
    ]

    private static let carrierRules: [(NSRegularExpression, String)] = [
        (rx(#"\bAmazon\b"#),               "Amazon"),
        (rx(#"\bFlipkart\b"#),             "Flipkart"),
        (rx(#"\bEkart\b"#),                "Ekart"),
        (rx(#"\bMyntra\b"#),               "Myntra"),
        (rx(#"\bMeesho\b"#),               "Meesho"),
        (rx(#"\bNykaa\b"#),                "Nykaa"),
        (rx(#"\bBlueDart\b|\bBlue\s+Dart\b"#), "BlueDart"),
        (rx(#"\bDTDC\b"#),                 "DTDC"),
        (rx(#"\bDelhivery\b"#),            "Delhivery"),
        (rx(#"\bEcom\s*Express\b"#),       "Ecom Express"),
        (rx(#"\bIndia\s*Post\b|\bINDIAPOST\b"#), "India Post"),
        (rx(#"\bXpressbees\b"#),           "Xpressbees"),
        (rx(#"\bShadowfax\b"#),            "Shadowfax"),
        (rx(#"\bShiprocket\b"#),           "Shiprocket"),
        (rx(#"\bFedEx\b"#),                "FedEx"),
        (rx(#"\bDHL\b"#),                  "DHL"),
        (rx(#"\bSwiggy\b"#),               "Swiggy"),
        (rx(#"\bZomato\b"#),               "Zomato"),
        (rx(#"\bBlinkit\b"#),              "Blinkit"),
        (rx(#"\bZepto\b"#),                "Zepto"),
        (rx(#"\bBigBasket\b"#),            "BigBasket"),
        (rx(#"\bJioMart\b"#),              "JioMart"),
        (rx(#"\bDunzo\b"#),                "Dunzo"),
    ]

    private static let orderIdRules: [NSRegularExpression] = [
        rx(#"order\s*(?:id|no\.?|number|#)?\s*:?\s*([A-Z0-9\-]{8,30})\b"#),
        rx(#"\b(OD\d{12,18})\b"#, []),
        rx(#"#(\d{3}-\d{7}-\d{7})\b"#, []),
    ]

    private static func tryDelivery(_ text: String, sender: String) -> NudgeParsedSMS.Content? {
        let ns = text as NSString
        let full = NSRange(location: 0, length: ns.length)
        guard deliveryGate.firstMatch(in: text, options: [], range: full) != nil else { return nil }

        // Detect carrier from combined sender+body
        let combined = sender + " " + text
        let cns = combined as NSString
        let cfull = NSRange(location: 0, length: cns.length)
        var carrier = ""
        for (p, name) in carrierRules where p.firstMatch(in: combined, options: [], range: cfull) != nil {
            carrier = name; break
        }

        // Extract tracking number
        var trackingNumber = ""
        var inferredCarrier = ""
        for (p, inferred) in awbRules {
            guard let m = p.firstMatch(in: text, options: [], range: full), m.numberOfRanges > 1,
                  let r = Range(m.range(at: 1), in: text)
            else { continue }
            let candidate = String(text[r])
            guard candidate.count >= 8 else { continue }
            trackingNumber = candidate
            if carrier.isEmpty && !inferred.isEmpty { inferredCarrier = inferred }
            break
        }
        guard !trackingNumber.isEmpty else { return nil }
        if carrier.isEmpty { carrier = inferredCarrier }

        // Build title
        var title = carrier.isEmpty ? "Package" : "\(carrier) Package"
        for p in orderIdRules {
            guard let m = p.firstMatch(in: text, options: [], range: full) else { continue }
            let r = m.range(at: m.numberOfRanges > 1 ? 1 : 0)
            if let range = Range(r, in: text) {
                let oid = String(text[range]).trimmingCharacters(in: .whitespaces)
                title = carrier.isEmpty ? "Order #\(oid)" : "\(carrier) #\(oid)"
            }
            break
        }

        return .delivery(title: title, trackingNumber: trackingNumber, carrier: carrier, notes: "")
    }
}

// MARK: - Due-item parsing

extension NudgeSMSParser {
    private static let amountRx = rx(#"(?:Rs\.?|INR|₹)\s*([\d,]+\.?\d*)"#)

    // Category signal patterns (ordered; first match wins)
    private static let categorySignals: [(DueCategory, NSRegularExpression)] = [
        (.electricity, rx(
            #"\b(?:electricity|electric\s+bill|power\s+bill|energy\s+bill|BESCOM|MSEDCL|BSES|TPDDL|TPSL|CESC|KSEB|WBSEDCL|UPPCL|PSPCL|MSEB|TNEB|SBPDCL)\b"#
        )),
        (.phone, rx(
            #"\b(?:mobile\s+bill|postpaid\s+bill|phone\s+bill|broadband\s+bill|internet\s+bill|fiber\s+bill|airtel|jio\s+(?:postpaid|bill|fiber)|vodafone|vi\s+(?:bill|postpaid)|BSNL|MTNL|JioFiber|ACT\s+(?:Fibernet|broadband))\b"#
        )),
        (.emi, rx(
            #"\b(?:EMI|equated\s+monthly\s+instal|loan\s+EMI|home\s+loan|car\s+loan|personal\s+loan|auto\s+loan|NACH\s*(?:auto\s*debit|DR|debit)|auto.?debit|mandate\s+debit|installment\s+due)\b"#
        )),
        (.fees, rx(
            #"\b(?:fees\s+due|tuition\s+fee|school\s+fees|college\s+fees|course\s+fee|exam\s+fee|admission\s+fee|semester\s+fee|hostel\s+fee)\b"#
        )),
        (.insurance, rx(
            #"\b(?:insurance\s+premium|premium\s+(?:due|amount)|LIC\s+(?:premium|policy|due)|policy\s+(?:premium|renewal|due)|health\s+insurance|life\s+insurance|term\s+(?:plan|insurance)|vehicle\s+insurance|motor\s+insurance|renewal\s+premium)\b"#
        )),
        (.interview, rx(
            #"\b(?:interview\s+(?:scheduled|confirmed|reminder|is\s+on|date|invitation)|scheduled\s+(?:an\s+)?interview|your\s+interview\s+(?:with|at|for)|shortlisted\s+for\s+interview|hiring\s+(?:round|process))\b"#
        )),
    ]

    // Due-date context markers — look for a date immediately after these
    private static let dueDatePrefixes = rx(
        #"(?:due\s+(?:on|by|date)\s*:?\s*|last\s+(?:date|pay\s+date)\s*:?\s*|payment\s+date\s*:?\s*|pay\s+(?:by|before|on)\s+|before\s+(?:the\s+)?due\s*|scheduled\s+(?:on|for)\s+|interview\s+(?:on|is\s+on|date\s*:?\s*)|confirmed\s+for\s+|date\s*:\s*)"#
    )

    // Date patterns
    private static let ddMonYYYY = rx(
        #"(\d{1,2})[-\s]*(Jan(?:uary)?|Feb(?:ruary)?|Mar(?:ch)?|Apr(?:il)?|May|Jun(?:e)?|Jul(?:y)?|Aug(?:ust)?|Sep(?:t(?:ember)?)?|Oct(?:ober)?|Nov(?:ember)?|Dec(?:ember)?)[-\s,]*(\d{2,4})"#
    )
    private static let monDDYYYY = rx(
        #"(Jan(?:uary)?|Feb(?:ruary)?|Mar(?:ch)?|Apr(?:il)?|May|Jun(?:e)?|Jul(?:y)?|Aug(?:ust)?|Sep(?:t(?:ember)?)?|Oct(?:ober)?|Nov(?:ember)?|Dec(?:ember)?)\s+(\d{1,2}),?\s+(\d{4})"#
    )
    private static let ddSlashYYYY = rx(#"(\d{1,2})/(\d{1,2})/(\d{4})"#, [])
    private static let ddDashYYYY  = rx(#"(\d{1,2})-(\d{2})-(\d{4})"#, [])

    private static let monthMap: [String: Int] = [
        "jan": 1, "january": 1, "feb": 2, "february": 2,
        "mar": 3, "march": 3,  "apr": 4, "april": 4,
        "may": 5, "jun": 6, "june": 6,   "jul": 7, "july": 7,
        "aug": 8, "august": 8, "sep": 9, "sept": 9, "september": 9,
        "oct": 10, "october": 10, "nov": 11, "november": 11,
        "dec": 12, "december": 12,
    ]

    // Provider name extractor per category (used for better titles)
    private static let providerRules: [(DueCategory, NSRegularExpression)] = [
        (.electricity, rx(#"\b(BESCOM|MSEDCL|BSES|TPDDL|TPSL|CESC|KSEB|WBSEDCL|UPPCL|PSPCL|MSEB|TNEB|Tata\s+Power|Adani\s+Electricity)\b"#)),
        (.phone,       rx(#"\b(Airtel|Jio(?:Fiber)?|Vodafone|Vi|BSNL|MTNL|ACT\s+Fibernet)\b"#)),
        (.emi,         rx(#"\b(Home\s+Loan|Car\s+Loan|Personal\s+Loan|Auto\s+Loan|Education\s+Loan|Vehicle\s+Loan)\s+EMI\b"#)),
        (.insurance,   rx(#"\b(LIC|Star\s+Health|HDFC\s+Life|SBI\s+Life|ICICI\s+Prudential|Max\s+Life|Bajaj\s+Allianz|Tata\s+AIA|New\s+India)\b"#)),
        (.interview,   rx(#"(?:interview\s+(?:with|at|for)|at|with)\s+([A-Z][A-Za-z\s&\.]{2,35}?)(?:\s+(?:is|on|for|has)|[,\.]|$)"#)),
    ]

    private static func tryDueItem(_ text: String, sender: String) -> NudgeParsedSMS.Content? {
        let ns = text as NSString
        let full = NSRange(location: 0, length: ns.length)

        var detectedCategory: DueCategory?
        for (cat, p) in categorySignals where p.firstMatch(in: text, options: [], range: full) != nil {
            detectedCategory = cat; break
        }
        guard let category = detectedCategory else { return nil }

        let amount  = extractAmount(text)
        guard let dueDate = extractDueDate(text) else { return nil }
        let title   = buildTitle(text: text, sender: sender, category: category)

        return .dueItem(category: category, title: title, amount: amount, dueDate: dueDate, notes: "")
    }

    static func extractAmount(_ text: String) -> Double {
        let ns = text as NSString
        let full = NSRange(location: 0, length: ns.length)
        guard let m = amountRx.firstMatch(in: text, options: [], range: full), m.numberOfRanges > 1,
              let r = Range(m.range(at: 1), in: text)
        else { return 0 }
        return Double(String(text[r]).replacingOccurrences(of: ",", with: "")) ?? 0
    }

    static func extractDueDate(_ text: String) -> Date? {
        let ns = text as NSString
        let full = NSRange(location: 0, length: ns.length)

        // Prefer a date right after a due-date keyword
        if let kwm = dueDatePrefixes.firstMatch(in: text, options: [], range: full) {
            let start  = kwm.range.location + kwm.range.length
            let length = min(55, ns.length - start)
            if length > 0 {
                let window = ns.substring(with: NSRange(location: start, length: length))
                if let d = tryAllDateFormats(window) { return d }
            }
        }
        // Fall back: scan entire body
        return tryAllDateFormats(text)
    }

    private static func tryAllDateFormats(_ text: String) -> Date? {
        let ns   = text as NSString
        let full = NSRange(location: 0, length: ns.length)
        let floor = Calendar.current.date(byAdding: .day, value: -7, to: Date())!

        func attempt(_ d: Int, _ m: Int, _ y: Int) -> Date? {
            var yy = y; if yy < 100 { yy += 2000 }
            guard let dt = makeDate(d: d, m: m, y: yy), dt > floor else { return nil }
            return dt
        }

        // DD Mon YYYY
        if let m = ddMonYYYY.firstMatch(in: text, options: [], range: full), m.numberOfRanges >= 4,
           let d = Int(ns.substring(with: m.range(at: 1))),
           let mo = monthMap[ns.substring(with: m.range(at: 2)).lowercased()],
           let y = Int(ns.substring(with: m.range(at: 3))) {
            if let dt = attempt(d, mo, y) { return dt }
        }
        // Mon DD YYYY
        if let m = monDDYYYY.firstMatch(in: text, options: [], range: full), m.numberOfRanges >= 4,
           let mo = monthMap[ns.substring(with: m.range(at: 1)).lowercased()],
           let d = Int(ns.substring(with: m.range(at: 2))),
           let y = Int(ns.substring(with: m.range(at: 3))) {
            if let dt = attempt(d, mo, y) { return dt }
        }
        // DD/MM/YYYY
        if let m = ddSlashYYYY.firstMatch(in: text, options: [], range: full), m.numberOfRanges >= 4,
           let d = Int(ns.substring(with: m.range(at: 1))),
           let mo = Int(ns.substring(with: m.range(at: 2))),
           let y = Int(ns.substring(with: m.range(at: 3))) {
            if let dt = attempt(d, mo, y) { return dt }
        }
        // DD-MM-YYYY
        if let m = ddDashYYYY.firstMatch(in: text, options: [], range: full), m.numberOfRanges >= 4,
           let d = Int(ns.substring(with: m.range(at: 1))),
           let mo = Int(ns.substring(with: m.range(at: 2))),
           let y = Int(ns.substring(with: m.range(at: 3))) {
            if let dt = attempt(d, mo, y) { return dt }
        }
        return nil
    }

    private static func makeDate(d: Int, m: Int, y: Int) -> Date? {
        guard (1...31).contains(d), (1...12).contains(m), (2020...2035).contains(y) else { return nil }
        var c = DateComponents()
        c.day = d; c.month = m; c.year = y; c.hour = 0; c.minute = 0
        return Calendar.current.date(from: c)
    }

    private static func buildTitle(text: String, sender: String, category: DueCategory) -> String {
        let combined = sender + " " + text
        let cns  = combined as NSString
        let cfull = NSRange(location: 0, length: cns.length)
        for (cat, p) in providerRules where cat == category {
            guard let m = p.firstMatch(in: combined, options: [], range: cfull) else { continue }
            let ridx = m.numberOfRanges > 1 ? 1 : 0
            guard let r = Range(m.range(at: ridx), in: combined) else { continue }
            let name = String(combined[r]).trimmingCharacters(in: .whitespaces)
            switch category {
            case .electricity: return "\(name) Bill"
            case .phone:       return "\(name) Bill"
            case .emi:         return name
            case .insurance:   return "\(name) Premium"
            case .interview:   return "Interview – \(name)"
            default:           return name
            }
        }
        switch category {
        case .electricity: return "Electricity Bill"
        case .phone:       return "Phone / Broadband Bill"
        case .emi:         return "Loan EMI"
        case .fees:        return "Fees Due"
        case .insurance:   return "Insurance Premium"
        case .interview:   return "Interview"
        case .other:       return "Payment Due"
        }
    }
}
