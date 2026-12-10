//
// This source file is part of the HealthKitOnFHIR open source project
//
// SPDX-FileCopyrightText: 2026 Stanford University and the project authors (see CONTRIBUTORS.md)
//
// SPDX-License-Identifier: MIT
//

import HealthKit
@testable import HealthKitOnFHIR
import Testing


/// Consistency checks for the default `HKSampleMapping.json` resource.
struct HKSampleMappingTests {
    private static let healthKitSystem = "http://developer.apple.com/documentation/healthkit"
    
    /// Every coding on the HealthKit code system must use the identifier of the sample type it is defined for.
    ///
    /// The codes are typed by hand in the mapping resource, which makes copy-and-paste mistakes easy; this catches them.
    @Test
    func healthKitCodingsMatchTheirSampleType() {
        let mapping = HKSampleMapping.default
        let entries: [(identifier: String, codings: [MappedCode])] = mapping.quantitySampleMapping.map { ($0.key.identifier, $0.value.codings) }
            + mapping.categorySampleMapping.map { ($0.key.identifier, $0.value.codings) }
            + mapping.correlationMapping.map { ($0.key.identifier, $0.value.codings) }
        #expect(entries.count > 150)
        for entry in entries {
            for coding in entry.codings where coding.system.absoluteString == Self.healthKitSystem {
                #expect(coding.code == entry.identifier, "\(entry.identifier) is mapped to the HealthKit code \(coding.code)")
            }
        }
    }
    
    /// Every quantity type must be mapped to a unit HealthKit can express its samples in.
    ///
    /// Otherwise converting a sample of that type fails, as `HKQuantity.doubleValue(for:)` only accepts compatible units.
    @Test
    func quantityUnitsAreCompatibleWithTheirSampleType() {
        // HealthKit expresses effort scores only in `appleEffortScore`, which needs iOS 18 / macOS 15,
        // while this package still supports iOS 17 / macOS 14.
        let effortScores: Set<String> = [
            "HKQuantityTypeIdentifierWorkoutEffortScore",
            "HKQuantityTypeIdentifierEstimatedWorkoutEffortScore"
        ]
        let mapping = HKSampleMapping.default.quantitySampleMapping
        #expect(mapping.count > 100)
        for (type, entry) in mapping {
            let compatible = type.is(compatibleWith: entry.unit.hkunit)
            if effortScores.contains(type.identifier) {
                withKnownIssue("Effort scores are mapped to `count`") {
                    #expect(compatible, "\(type.identifier) is mapped to \(entry.unit.hkunit.unitString)")
                }
            } else {
                #expect(compatible, "\(type.identifier) is mapped to \(entry.unit.hkunit.unitString)")
            }
        }
    }
}
