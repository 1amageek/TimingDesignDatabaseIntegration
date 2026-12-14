import CircuiteFoundation
import DesignDatabaseCore
import LogicDesignDatabaseSchema
import ParasiticDesignDatabaseSchema
import Foundation
import StandardCellLibraryDesignDatabaseSchema
import Testing
import TimingCore
import TimingDesignDatabaseSchema

@Suite("Timing DesignDatabase schema")
struct TimingDatabaseSchemaTests {
    @Test("timing design and dependency bindings round-trip canonically")
    func canonicalRoundTrip() throws {
        let state = try makeState()
        let data = try TimingDatabaseCanonicalCodec.encode(state)

        #expect(try TimingDatabaseCanonicalCodec.decode(data) == state)
        #expect(state.design.ports.map(\.name) == ["clk", "out"])
        #expect(state.libraries.map(\.name) == ["fixture-library"])
    }

    @Test("canonical timing state preserves port aliases and constant drivers")
    func aliasAndConstantRoundTrip() throws {
        let fixture = try makeBindings()
        let design = TimingDesign(topDesignName: "top", ports: [
            .init(name: "clk", direction: .input), .init(name: "alias", direction: .output, net: "clk"),
            .init(name: "out", direction: .output, net: "tie")], instances: [],
            nets: [.init(name: "clk"), .init(name: "tie", constant: .one)])
        let state = try TimingDatabaseState(sourceLogic: fixture.logic, sourceLibrary: fixture.library,
            designArtifact: fixture.designArtifact, constraintArtifact: fixture.constraintArtifact,
            design: design, constraints: fixture.constraints, libraries: fixture.libraries)
        let decoded = try TimingDatabaseCanonicalCodec.decode(TimingDatabaseCanonicalCodec.encode(state))
        #expect(decoded == state && decoded.design.schemaVersion == 2)
        #expect(decoded.design.ports.first { $0.name == "alias" }?.netName == "clk")
        #expect(decoded.design.ports.first { $0.name == "out" }?.netName == "tie")
        #expect(decoded.design.net(named: "tie").constant == .one)
    }

    @Test("canonical timing state preserves distributed CAP source inventory without reduction")
    func distributedParasiticsRoundTrip() throws {
        let fixture = try makeBindings()
        let inventory = try SPEFParser().parse(Data("*D_NET out 10\n*CAP\n1 out:1 3\n2 out:1 out:2 7\n*RES\n1 out:1 out:2 100\n*END\n".utf8))
        let binding = try ParasiticDatabaseFacetSourceBinding(
            sourceRevision: fixture.logic.sourceRevision, sourceRootDigest: timingDigest("14"))
        let state = try TimingDatabaseState(sourceLogic: fixture.logic, sourceLibrary: fixture.library,
            sourceParasitics: binding, designArtifact: fixture.designArtifact,
            constraintArtifact: fixture.constraintArtifact, design: fixture.design,
            constraints: fixture.constraints, libraries: fixture.libraries, parasitics: inventory)
        let decoded = try TimingDatabaseCanonicalCodec.decode(TimingDatabaseCanonicalCodec.encode(state))
        #expect(decoded.parasitics == inventory)
        #expect(decoded.parasitics?.networks.first?.capacitances.last?.second?.name == "out:2")
        #expect(decoded.parasitics?.networks.first?.declaredCapacitance == 10)
        #expect(decoded.parasitics?.networks.first?.resistanceInventory == 100)
        var old = try #require(JSONSerialization.jsonObject(with: TimingDatabaseCanonicalCodec.encode(state)) as? [String: Any])
        old["schemaVersion"] = 1
        #expect(throws: TimingDatabaseSchemaError.self) {
            _ = try TimingDatabaseCanonicalCodec.decode(JSONSerialization.data(withJSONObject: old))
        }
    }

    @Test("equal resistance totals retain different SPEF topology and delimiter")
    func distinctDistributedSources() throws {
        let fixture = try makeBindings()
        let binding = try ParasiticDatabaseFacetSourceBinding(
            sourceRevision: fixture.logic.sourceRevision, sourceRootDigest: timingDigest("14"))
        func state(_ inventory: TimingParasitics) throws -> TimingDatabaseState {
            try TimingDatabaseState(
                sourceLogic: fixture.logic, sourceLibrary: fixture.library,
                sourceParasitics: binding, designArtifact: fixture.designArtifact,
                constraintArtifact: fixture.constraintArtifact, design: fixture.design,
                constraints: fixture.constraints, libraries: fixture.libraries, parasitics: inventory)
        }
        let text = """
        *DELIMITER |
        *D_NET out 0
        *CONN
        *P sink|pin O
        *P driver I
        *RES
        1 driver out|1 0
        2 out|1 sink|pin 100
        *END
        """
        let source = try SPEFParser().parse(Data(text.utf8))
        let rerouted = text.replacingOccurrences(of: "2 out|1 sink|pin", with: "2 driver sink|pin")
        let changed = try SPEFParser().parse(Data(rerouted.utf8))
        let baseline = try state(source)
        let bytes = try TimingDatabaseCanonicalCodec.encode(baseline)
        let decoded = try TimingDatabaseCanonicalCodec.decode(bytes)
        #expect(decoded.parasitics == source)
        #expect(decoded.parasitics?.pinDelimiter == "|")
        #expect(decoded.parasitics?.networks.first?.resistances.first?.resistance == 0)
        #expect(source.networks.first?.resistanceInventory == changed.networks.first?.resistanceInventory)
        let other = try state(changed)
        #expect(try TimingDatabaseCanonicalCodec.encode(other) != bytes)
        let network = try #require(source.networks.first)
        let reversed = TimingParasitics(pinDelimiter: "|", networks: [
            .init(name: network.name, resistanceInventory: network.resistanceInventory,
                  resistances: network.resistances.reversed(), connections: network.connections.reversed())
        ])
        #expect(try state(reversed) == baseline)
        let omitted = text.replacingOccurrences(of: "*P sink|pin O\n", with: "")
        #expect(throws: TimingError.spefOwnership(.unknownEndpoint(line: 7, endpoint: "sink|pin"))) {
            _ = try SPEFParser().parse(Data(omitted.utf8))
        }
        let legacyBytes = Data(#"{"schemaVersion":2,"networks":[]}"#.utf8)
        let legacy = try JSONDecoder().decode(TimingParasitics.self, from: legacyBytes)
        let legacyState = try state(legacy)
        let persisted = try TimingDatabaseCanonicalCodec.encode(legacyState)
        let restored = try TimingDatabaseCanonicalCodec.decode(persisted)
        #expect(restored.parasitics == legacy)
        #expect(restored.parasitics?.hasDistributedTopology == false)
    }

    @Test("invalid clocks are rejected before candidate preparation")
    func invalidClockIsRejected() throws {
        let fixture = try makeBindings()
        let invalid = TimingConstraintSet(
            clocks: [
                TimingConstraintSet.Clock(
                    name: "clk",
                    source: "missing",
                    period: -1
                ),
            ]
        )

        #expect(throws: TimingDatabaseSchemaError.self) {
            try TimingDatabaseState(
                sourceLogic: fixture.logic,
                sourceLibrary: fixture.library,
                designArtifact: fixture.designArtifact,
                constraintArtifact: fixture.constraintArtifact,
                design: fixture.design,
                constraints: invalid,
                libraries: fixture.libraries
            )
        }
    }

    @Test("parasitic data cannot exist without an exact parasitic root")
    func parasiticDataRequiresBinding() throws {
        let fixture = try makeBindings()

        #expect(throws: TimingDatabaseSchemaError.self) {
            try TimingDatabaseState(
                sourceLogic: fixture.logic,
                sourceLibrary: fixture.library,
                designArtifact: fixture.designArtifact,
                constraintArtifact: fixture.constraintArtifact,
                design: fixture.design,
                constraints: fixture.constraints,
                libraries: fixture.libraries,
                parasitics: TimingParasitics(
                    designName: "top",
                    networks: [
                        TimingParasitics.Network(name: "clk"),
                    ]
                )
            )
        }
    }
}

private struct TimingBindings {
    let logic: LogicDatabaseExactFacetBinding
    let library: StandardCellLibraryFacetSourceBinding
    let designArtifact: ArtifactReference
    let constraintArtifact: ArtifactReference
    let design: TimingDesign
    let constraints: TimingConstraintSet
    let libraries: [TimingLibrary]
}

private func makeState() throws -> TimingDatabaseState {
    let fixture = try makeBindings()
    return try TimingDatabaseState(
        sourceLogic: fixture.logic,
        sourceLibrary: fixture.library,
        designArtifact: fixture.designArtifact,
        constraintArtifact: fixture.constraintArtifact,
        design: fixture.design,
        constraints: fixture.constraints,
        libraries: fixture.libraries
    )
}

private func makeBindings() throws -> TimingBindings {
    let databaseID = try DesignDatabaseID(high: 31, low: 32)
    let revision = DesignRevisionReference(
        databaseID: databaseID,
        revisionID: DesignRevisionID(high: 33, low: 34)
    )
    let logic = LogicDatabaseExactFacetBinding(
        sourceRevision: revision,
        sourceFacet: .gate,
        sourceRootDigest: try timingDigest("10")
    )
    let library = try StandardCellLibraryFacetSourceBinding(
        sourceRevision: revision,
        sourceRootDigest: try timingDigest("11")
    )
    let design = TimingDesign(
        topDesignName: "top",
        ports: [
            TimingDesign.Port(name: "out", direction: .output),
            TimingDesign.Port(name: "clk", direction: .input, clock: "clk"),
        ],
        instances: [],
        nets: [
            TimingDesign.Net(name: "out"),
            TimingDesign.Net(name: "clk"),
        ]
    )
    let constraints = TimingConstraintSet(
        clocks: [
            TimingConstraintSet.Clock(
                name: "clk",
                source: "clk",
                period: 1e-9
            ),
        ]
    )
    return TimingBindings(
        logic: logic,
        library: library,
        designArtifact: try timingArtifact(
            byte: "12",
            kind: .netlist,
            format: .verilog
        ),
        constraintArtifact: try timingArtifact(
            byte: "13",
            kind: .constraints,
            format: .sdc
        ),
        design: design,
        constraints: constraints,
        libraries: [TimingLibrary(name: "fixture-library")]
    )
}

private func timingArtifact(
    byte: String,
    kind: ArtifactKind,
    format: ArtifactFormat
) throws -> ArtifactReference {
    try ArtifactReference(
        digest: timingDigest(byte),
        byteCount: 100,
        descriptor: ArtifactDescriptor(
            role: .input,
            kind: kind,
            format: format
        )
    )
}

private func timingDigest(_ byte: String) throws -> ContentDigest {
    try ContentDigest(
        algorithm: .sha256,
        hexadecimalValue: String(repeating: byte, count: 32)
    )
}
