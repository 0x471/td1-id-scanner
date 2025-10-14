import SwiftUI
import NFCPassportReader

// Share Sheet for exporting files
struct ShareSheet: UIViewControllerRepresentable {
    let items: [Any]
    
    func makeUIViewController(context: Context) -> UIActivityViewController {
        let controller = UIActivityViewController(activityItems: items, applicationActivities: nil)
        return controller
    }
    
    func updateUIViewController(_ uiViewController: UIActivityViewController, context: Context) {}
}

struct ContentView: View {
    @State private var statusMessage = "Ready to scan ID"
    @State private var signatureAlgorithm = ""
    @State private var isScanning = false
    @State private var sodHexDump = ""
    @State private var allDataGroups = ""
    @State private var documentInfo = ""
    @State private var savedFiles: [URL] = []
    @State private var showShareSheet = false
    
    var body: some View {
        ScrollView {
            VStack(spacing: 20) {
                Text("ICAO9303 TD1 ID NFC Reader")
                    .font(.title)
                    .bold()
                
                Text(statusMessage)
                    .multilineTextAlignment(.center)
                    .padding()
                    .foregroundColor(isScanning ? .blue : .primary)
                
                if !documentInfo.isEmpty {
                    VStack(alignment: .leading) {
                        Text("Document Info:")
                            .font(.headline)
                        Text(documentInfo)
                            .font(.system(.caption, design: .monospaced))
                            .padding()
                            .background(Color.blue.opacity(0.1))
                            .cornerRadius(8)
                    }
                }
                
                if !signatureAlgorithm.isEmpty {
                    VStack(alignment: .leading) {
                        Text("Signature Algorithm:")
                            .font(.headline)
                        Text(signatureAlgorithm)
                            .font(.system(.body, design: .monospaced))
                            .padding()
                            .background(Color.gray.opacity(0.2))
                            .cornerRadius(8)
                    }
                }
                
                if !sodHexDump.isEmpty {
                    VStack(alignment: .leading) {
                        Text("SOD Hex (first 500 bytes):")
                            .font(.headline)
                        ScrollView(.horizontal) {
                            Text(sodHexDump)
                                .font(.system(size: 10, design: .monospaced))
                                .padding()
                        }
                        .frame(maxHeight: 100)
                        .background(Color.gray.opacity(0.1))
                        .cornerRadius(8)
                    }
                }
                
                if !allDataGroups.isEmpty {
                    VStack(alignment: .leading) {
                        Text("Available Data Groups:")
                            .font(.headline)
                        Text(allDataGroups)
                            .font(.system(.caption, design: .monospaced))
                            .padding()
                            .background(Color.green.opacity(0.1))
                            .cornerRadius(8)
                    }
                }
                
                Button("Scan ID") {
                    scanID()
                }
                .buttonStyle(.borderedProminent)
                .disabled(isScanning)
                
                if !savedFiles.isEmpty {
                    Button(action: { showShareSheet = true }) {
                        HStack {
                            Image(systemName: "square.and.arrow.up")
                            Text("Share/Export Files")
                        }
                    }
                    .buttonStyle(.bordered)
                    .tint(.green)
                }
                
                VStack(alignment: .leading, spacing: 10) {
                    Text("Check digits will be calculated automatically")
                        .font(.headline)
                        .foregroundColor(.red)
                    Text("Enter ONLY the base data from your MRZ:")
                    Text("- Document Number: 8-9 chars")
                    Text("- Birth Date: YYMMDD")
                    Text("- Expiry Date: YYMMDD")
                    Text("\nCheck the BACK of your ID card for the MRZ (3 lines of text)")
                        .font(.caption)
                        .foregroundColor(.orange)
                }
                .font(.caption)
                .foregroundColor(.gray)
                .padding()
                .background(Color.yellow.opacity(0.1))
                .cornerRadius(8)
            }
            .padding()
        }
        .sheet(isPresented: $showShareSheet) {
            if !savedFiles.isEmpty {
                ShareSheet(items: savedFiles)
            }
        }
    }
    
    // ICAO 9303 Check Digit Calculation
    func calculateCheckDigit(_ input: String) -> String {
        let weights = [7, 3, 1]
        var sum = 0
        
        for (index, char) in input.enumerated() {
            let value: Int
            if char.isNumber {
                value = Int(String(char))!
            } else if char == "<" {
                value = 0
            } else {
                // A=10, B=11, ..., Z=35
                value = Int(char.asciiValue! - 55)
            }
            sum += value * weights[index % 3]
        }
        
        return String(sum % 10)
    }
    
    func scanID() {
        isScanning = true
        statusMessage = "Hold your phone near the ID card..."
        signatureAlgorithm = ""
        sodHexDump = ""
        allDataGroups = ""
        documentInfo = ""
        
        // README: Replace your MRZ data here!!!
        let documentNumber = ""  // Your actual doc number (9 chars in this case)
        let dateOfBirth = ""       // Your birth date YYMMDD
        let expiryDate = ""        // Your expiry date YYMMDD
        
        // Calculate check digits
        let docCheckDigit = calculateCheckDigit(documentNumber)
        let birthCheckDigit = calculateCheckDigit(dateOfBirth)
        let expiryCheckDigit = calculateCheckDigit(expiryDate)
        
        // Construct proper MRZ key with ALL check digits
        let mrzKey = documentNumber + docCheckDigit + dateOfBirth + birthCheckDigit + expiryDate + expiryCheckDigit
        
        print("Document Number: \(documentNumber) + Check: \(docCheckDigit)")
        print("Birth Date: \(dateOfBirth) + Check: \(birthCheckDigit)")
        print("Expiry Date: \(expiryDate) + Check: \(expiryCheckDigit)")
        print("Final MRZ Key: \(mrzKey) (length: \(mrzKey.count))")
        print("Breakdown: \(documentNumber)[\(docCheckDigit)] + \(dateOfBirth)[\(birthCheckDigit)] + \(expiryDate)[\(expiryCheckDigit)]")
        
        if mrzKey.count != 23 && mrzKey.count != 24 {
            statusMessage = "ERROR: MRZ key must be 23 or 24 characters!\nGot: \(mrzKey.count)\nExpected: (8 or 9)+1+6+1+6+1"
            isScanning = false
            return
        }
        
        Task {
            do {
                let passportReader = PassportReader()
                
                // Request all available data groups including SOD
                let dataGroups: [DataGroupId] = [
                    .COM, .DG1, .DG2, .DG3, .DG4, .DG5, .DG6, .DG7, .DG8,
                    .DG9, .DG10, .DG11, .DG12, .DG13, .DG14, .DG15, .DG16,
                    .SOD  // Security Object Document - contains DSC!
                ]
                
                print("Starting NFC scan with corrected MRZ...")
                
                // Read the passport/ID
                let passport = try await passportReader.readPassport(
                    mrzKey: mrzKey,
                    tags: dataGroups
                )
                
                await MainActor.run {
                    processPassportData(passport)
                }
                
            } catch NFCPassportReaderError.ResponseError(let msg, let sw1, let sw2) {
                await MainActor.run {
                    statusMessage = "NFC Error: \(msg)\nStatus: SW1=\(String(format: "%02X", sw1)) SW2=\(String(format: "%02X", sw2))"
                    
                    if sw1 == 0x63 && sw2 == 0x00 {
                        statusMessage += "\n\nAuthentication failed!\n\nDouble-check your MRZ data:"
                        statusMessage += "\n• Document number (8 chars)"
                        statusMessage += "\n• Birth date (YYMMDD)"
                        statusMessage += "\n• Expiry date (YYMMDD)"
                    } else if sw1 == 0x69 && sw2 == 0x82 {
                        statusMessage += "\n\nSecurity status not satisfied!"
                        statusMessage += "\nThis usually means wrong MRZ data."
                        statusMessage += "\n\nVerify from the MRZ line on your ID:"
                        statusMessage += "\nFormat: ID[COUNTRY][DOC-NUM][CHECK][COUNTRY][BIRTH][CHECK]..."
                    } else if sw1 == 0x6A && sw2 == 0x82 {
                        statusMessage += "\n\nFile not found - this data group might not exist"
                    }
                    isScanning = false
                }
            } catch {
                await MainActor.run {
                    statusMessage = "Error: \(error.localizedDescription)\n\nChecklist:\n1. NFC is enabled\n2. MRZ data is EXACT (check your ID card)\n3. Card positioned correctly\n4. Remove any phone case"
                    isScanning = false
                }
            }
        }
    }
    
    func processPassportData(_ passport: NFCPassportModel) {
        var foundDataGroups: [String] = []
        var sodData: Data?
        
        print("Processing passport data...")
        
        // Extract basic document info
        if !passport.documentType.isEmpty {
            documentInfo += "Type: \(passport.documentType)\n"
        }
        if !passport.documentNumber.isEmpty {
            documentInfo += "Number: \(passport.documentNumber)\n"
        }
        if !passport.issuingAuthority.isEmpty {
            documentInfo += "Authority: \(passport.issuingAuthority)\n"
        }
        
        // Process data groups
        let dataGroups = passport.dataGroupsRead
        print("Found \(dataGroups.count) data groups")
        
        for (groupId, dataGroup) in dataGroups {
            let dataArray: [UInt8] = dataGroup.data
            let data = Data(dataArray)
            foundDataGroups.append("\(groupId): \(data.count) bytes")
            
            print("📁 \(groupId): \(data.count) bytes")
            
            // Capture SOD
            if groupId == .SOD {
                sodData = data
                print("Found SOD data: \(data.count) bytes")
                
                // Preview SOD structure
                let preview = data.prefix(100).map { String(format: "%02x", $0) }.joined(separator: " ")
                print("   SOD Preview: \(preview)")
            }
        }
        
        // Process SOD if found
        if let sod = sodData {
            analyzeSOD(sod)
        } else {
            statusMessage = "SOD not found - it might not be requested or available"
            print("Available data groups: \(dataGroups.keys)")
        }
        
        // Document signing certificate
        if let cert = passport.documentSigningCertificate {
            print("Found document signing certificate (X509Wrapper)")
        }
        
        // Check for specific data groups
        if dataGroups[.COM] != nil {
            foundDataGroups.insert("COM (Common Data)", at: 0)
        }
        if dataGroups[.DG1] != nil {
            foundDataGroups.insert("DG1 (MRZ Info)", at: 0)
        }
        if dataGroups[.DG2] != nil {
            foundDataGroups.insert("DG2 (Face Image)", at: 0)
        }
        if dataGroups[.DG7] != nil {
            foundDataGroups.insert("DG7 (Signature)", at: 0)
        }
        if dataGroups[.SOD] != nil {
            foundDataGroups.insert("SOD (Security Object)", at: 0)
        }
        
        allDataGroups = foundDataGroups.joined(separator: "\n")
        isScanning = false
    }
    
    func analyzeSOD(_ data: Data) {
        print("Analyzing SOD data: \(data.count) bytes")
        
        let hexString = data.map { String(format: "%02x", $0) }.joined()
        
        // Show hex dump for debugging
        sodHexDump = String(hexString.prefix(1000))
            .enumerated()
            .map { $0.offset % 32 == 31 ? "\($0.element)\n" : "\($0.element)" }
            .joined()
        
        // Comprehensive algorithm detection with OIDs
        let algorithms = [
            // RSA Signatures
            "06092a864886f70d01010b": "SHA-256 with RSA (most common)",
            "06092a864886f70d01010a": "RSASSA-PSS",
            "06092a864886f70d010105": "SHA-1 with RSA",
            "06092a864886f70d01010d": "SHA-512 with RSA",
            "06092a864886f70d01010e": "SHA-224 with RSA",
            
            // ECDSA Signatures
            "06082a8648ce3d040302": "ECDSA with SHA-256",
            "06082a8648ce3d040303": "ECDSA with SHA-384",
            "06082a8648ce3d040304": "ECDSA with SHA-512",
            
            // Hash algorithms
            "060960864801650304012a": "SHA-256 Hash",
            "060960864801650304012c": "SHA-384 Hash",
            "060960864801650304012d": "SHA-512 Hash",
            
            // PKCS#7 / CMS
            "06092a864886f70d010702": "PKCS#7 SignedData",
            "06092a864886f70d010701": "PKCS#7 Data",
        ]
        
        var foundAlgorithms: [String] = []
        var foundOIDs: Set<String> = []
        
        for (oid, name) in algorithms {
            if hexString.contains(oid) {
                foundAlgorithms.append("\(name) [OID: \(oid)]")
                foundOIDs.insert(oid)
                print("Found \(name)")
            }
        }
        
        // Look for certificate structures
        if hexString.contains("308") { // SEQUENCE tag
            print("Found ASN.1 SEQUENCE structures (likely certificates)")
        }
        
        // Look for RSA public key markers
        if hexString.contains("06092a864886f70d010101") {
            foundAlgorithms.append("RSA Encryption (public key found)")
            print("Found RSA public key OID")
        }
        
        if !foundAlgorithms.isEmpty {
            signatureAlgorithm = foundAlgorithms.joined(separator: "\n")
            statusMessage = "Success! SOD analyzed\n\n\(foundAlgorithms.count) algorithm(s) found"
        } else {
            signatureAlgorithm = "Unknown - check hex dump below"
            statusMessage = "Could not identify algorithms\nCheck hex dump for manual analysis"
        }
        
        // Save all the data
        saveSOD(data)
    }
    
    func saveSOD(_ data: Data) {
        let documentsPath = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
        let dateFormatter = DateFormatter()
        dateFormatter.dateFormat = "yyyyMMdd_HHmmss"
        let timestamp = dateFormatter.string(from: Date())
        
        let sodFile = documentsPath.appendingPathComponent("id_sod_\(timestamp).bin")
        let derFile = documentsPath.appendingPathComponent("id_sod_\(timestamp).der")
        let hexFile = documentsPath.appendingPathComponent("id_sod_\(timestamp).hex")
        let txtFile = documentsPath.appendingPathComponent("id_sod_\(timestamp)_analysis.txt")
        
        // Clear previous files
        savedFiles = []
        
        do {
            // Save binary (same as .der for SOD)
            try data.write(to: sodFile)
            try data.write(to: derFile)
            
            // Save hex representation
            let hexBytes = data.map { String(format: "%02x", $0) }
            var formattedHex = ""
            for (index, byte) in hexBytes.enumerated() {
                formattedHex += byte
                if (index + 1) % 16 == 0 {
                    formattedHex += "\n"
                } else {
                    formattedHex += " "
                }
            }
            try formattedHex.write(to: hexFile, atomically: true, encoding: .utf8)
            
            // Create analysis
            var analysis = """
            FILES SAVED:
            - \(sodFile.lastPathComponent) (raw binary)
            - \(derFile.lastPathComponent) (DER encoded)
            - \(hexFile.lastPathComponent) (hex dump)
            - \(txtFile.lastPathComponent) (this file)
            
            ASN.1 STRUCTURE PREVIEW:
            \(parseASN1Structure(data, maxDepth: 5, maxElements: 50))
            
            HEX DUMP (first 500 bytes):
            \(data.prefix(500).map { String(format: "%02x", $0) }.enumerated().map {
                $0.offset % 16 == 15 ? "\($0.element)\n" : "\($0.element) "
            }.joined())
            """
            
            try analysis.write(to: txtFile, atomically: true, encoding: .utf8)
            
            // Store file URLs for sharing
            savedFiles = [sodFile, derFile, hexFile, txtFile]
            
            statusMessage += "\n\nFiles saved successfully!"
            statusMessage += "\nTap 'Share/Export Files' button to save to your computer"
            
            print("Files saved:")
            print("   Binary: \(sodFile.path)")
            print("   DER: \(derFile.path)")
            print("   Hex: \(hexFile.path)")
            print("   Analysis: \(txtFile.path)")
            
        } catch {
            statusMessage += "\n\nError saving: \(error.localizedDescription)"
            print("Save error: \(error)")
        }
    }
    
    func parseASN1Structure(_ data: Data, maxDepth: Int = 10, maxElements: Int = 100) -> String {
        var result = ""
        var elementCount = 0
        
        func parseElement(at offset: Int, depth: Int) -> (String, Int) {
            guard offset < data.count && depth < maxDepth && elementCount < maxElements else {
                return ("", offset)
            }
            
            elementCount += 1
            let indent = String(repeating: "  ", count: depth)
            let tag = data[offset]
            
            var description = ""
            var currentOffset = offset + 1
            
            // Parse length
            guard currentOffset < data.count else { return (description, currentOffset) }
            var length = Int(data[currentOffset])
            currentOffset += 1
            
            if length > 127 {
                let numBytes = length & 0x7F
                length = 0
                for _ in 0..<numBytes {
                    guard currentOffset < data.count else { break }
                    length = (length << 8) | Int(data[currentOffset])
                    currentOffset += 1
                }
            }
            
            // Describe tag
            let tagName: String
            switch tag {
            case 0x30: tagName = "SEQUENCE"
            case 0x31: tagName = "SET"
            case 0x06: tagName = "OBJECT IDENTIFIER"
            case 0x04: tagName = "OCTET STRING"
            case 0x05: tagName = "NULL"
            case 0x17: tagName = "UTCTime"
            case 0x18: tagName = "GeneralizedTime"
            case 0x02: tagName = "INTEGER"
            case 0x03: tagName = "BIT STRING"
            case 0xA0...0xAF: tagName = "CONTEXT[\(tag & 0x0F)]"
            default: tagName = "TAG(0x\(String(format: "%02X", tag)))"
            }
            
            description += "\(indent)\(tagName) [\(length) bytes]"
            
            // For OIDs, decode them
            if tag == 0x06 && length < 50 && currentOffset + length <= data.count {
                let oidBytes = data[currentOffset..<currentOffset + length]
                let oidHex = oidBytes.map { String(format: "%02x", $0) }.joined()
                description += " = \(oidHex)"
            }
            
            description += "\n"
            
            // Parse children for constructed types
            if tag == 0x30 || tag == 0x31 || (tag & 0x20) == 0x20 {
                let endOffset = min(currentOffset + length, data.count)
                while currentOffset < endOffset && elementCount < maxElements {
                    let (childDesc, newOffset) = parseElement(at: currentOffset, depth: depth + 1)
                    description += childDesc
                    if newOffset <= currentOffset { break } // Prevent infinite loop
                    currentOffset = newOffset
                }
            } else {
                currentOffset += length
            }
            
            return (description, currentOffset)
        }
        
        let (structure, _) = parseElement(at: 0, depth: 0)
        return structure.isEmpty ? "Unable to parse ASN.1 structure" : structure
    }
}
