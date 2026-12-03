//
// This source file is part of the HealthKitOnFHIR open source project
//
// SPDX-FileCopyrightText: 2026 Stanford University and the project authors (see CONTRIBUTORS.md)
//
// SPDX-License-Identifier: MIT
//

import FHIRModelsExtensions
import Foundation
import HealthKit
@testable import HealthKitOnFHIR
import ModelsR4
import Testing


/// Tests for how the metadata extension builder encodes boolean and numeric metadata values.
struct MetadataExtensionTests {
    private static func observation(metadata: [String: Any]) throws -> Observation {
        let sample = HKQuantitySample(
            type: HKQuantityType(.stepCount),
            quantity: HKQuantity(unit: .count(), doubleValue: 42),
            start: Date(timeIntervalSince1970: 1_000_000),
            end: Date(timeIntervalSince1970: 1_000_060),
            metadata: metadata
        )
        return try #require(sample.resource().get(if: Observation.self))
    }

    private static func metadataExtension(of observation: Observation) throws -> Extension {
        try #require(observation.extension?.first { $0.url == FHIRExtensionUrls.metadata })
    }

    private static func decimal(_ string: String) throws -> Extension.ValueX {
        .decimal(FHIRPrimitive(FHIRDecimal(try #require(Decimal(string: string, locale: Locale(identifier: "en_US_POSIX"))))))
    }


    @Test
    func booleanMetadataIsEncodedAsDecimal() throws {
        // 1.x keeps encoding booleans as the decimals 1 and 0 so that the output of a patch update does not change.
        let observation = try Self.observation(metadata: [
            HKMetadataKeyWasUserEntered: true,
            "customFlag": false,
            "customCount": 3
        ])
        let metadata = try Self.metadataExtension(of: observation)
        try checkProperty(in: metadata, [HKMetadataKeyWasUserEntered], value: try Self.decimal("1"))
        try checkProperty(in: metadata, ["customFlag"], value: try Self.decimal("0"))
        try checkProperty(in: metadata, ["customCount"], value: try Self.decimal("3"))
    }


    @Test
    func unrepresentableNumericMetadataIsSkipped() throws {
        let observation = try Self.observation(metadata: [
            "positiveInfinity": Double.infinity,
            "negativeInfinity": -Double.infinity,
            "notANumber": Double.nan,
            "tooLargeForDecimal": Double.greatestFiniteMagnitude,
            "finite": 1.5
        ])
        let metadata = try Self.metadataExtension(of: observation)
        #expect(metadata.extension?.count == 1)
        try checkProperty(in: metadata, ["positiveInfinity"], value: nil)
        try checkProperty(in: metadata, ["negativeInfinity"], value: nil)
        try checkProperty(in: metadata, ["notANumber"], value: nil)
        try checkProperty(in: metadata, ["tooLargeForDecimal"], value: nil)
        try checkProperty(in: metadata, ["finite"], value: try Self.decimal("1.5"))

        // The encoded observation is valid JSON, and its metadata decodes back unchanged.
        let decoded = try JSONDecoder().decode(Observation.self, from: JSONEncoder().encode(observation))
        #expect(try Self.metadataExtension(of: decoded) == metadata)
    }


    @Test
    func numericMetadataKeepsItsShortestDecimalRepresentation() throws {
        let observation = try Self.observation(metadata: [
            "bodyTemperature": 98.6,
            "weight": 72.4,
            "float": Float(0.5),
            "integer": 9_007_199_254_740_993 as Int64, // not exactly representable as a Double
            "decimal": NSDecimalNumber(string: "0.123456789012345678901234567")
        ])
        let metadata = try Self.metadataExtension(of: observation)
        try checkProperty(in: metadata, ["bodyTemperature"], value: try Self.decimal("98.6"))
        try checkProperty(in: metadata, ["weight"], value: try Self.decimal("72.4"))
        try checkProperty(in: metadata, ["float"], value: try Self.decimal("0.5"))
        try checkProperty(in: metadata, ["integer"], value: try Self.decimal("9007199254740993"))
        try checkProperty(in: metadata, ["decimal"], value: try Self.decimal("0.123456789012345678901234567"))
        let json = try #require(String(data: JSONEncoder().encode(observation), encoding: .utf8))
        #expect(json.contains("98.6"))
        #expect(!json.contains("98.59999"))
        #expect(!json.contains("72.40000"))
    }


    @Test
    func onlyUnrepresentableMetadataAddsNoExtension() throws {
        let observation = try Self.observation(metadata: ["positiveInfinity": Double.infinity])
        #expect(observation.extension?.contains { $0.url == FHIRExtensionUrls.metadata } != true)
    }
}
