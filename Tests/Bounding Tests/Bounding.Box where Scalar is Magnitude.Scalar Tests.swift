import Bounding
import Testing

@Suite struct `Bounding.Box where Scalar is Magnitude.Scalar Tests` {
    typealias Box = Bounding.Box<Double>
    typealias Place = Vector<3, Double>

    static let unit = Box(lower: Place(x: 0, y: 0, z: 0), upper: Place(x: 1, y: 1, z: 1))

    struct Source: RandomNumberGenerator {
        var state: UInt64

        mutating func next() -> UInt64 {
            state &+= 0x9E37_79B9_7F4A_7C15
            var mixed = state
            mixed = (mixed ^ (mixed >> 30)) &* 0xBF58_476D_1CE4_E5B9
            mixed = (mixed ^ (mixed >> 27)) &* 0x94D0_49BB_1331_11EB
            return mixed ^ (mixed >> 31)
        }
    }

    static func box(_ source: inout Source) -> Box {
        let place = { (source: inout Source) in
            Place(InlineArray { _ in Double(Int.random(in: -4...4, using: &source)) })
        }
        return Box(around: place(&source), place(&source))
    }

    static func shifted(_ box: Box, by shift: Place) -> Box {
        Box(lower: box.lower + shift, upper: box.upper + shift)
    }
}

extension `Bounding.Box where Scalar is Magnitude.Scalar Tests` {
    @Test func `The intersection holds exactly the points both boxes hold, wherever the pair is moved`() {
        var source = Source(state: 1)
        let shift = Place(x: 8, y: -3, z: 5)
        for _ in 0..<200 {
            let (first, second) = (Self.box(&source), Self.box(&source))
            let shared = first.intersection(second)
            for x in -4...4 {
                for y in -4...4 {
                    for z in -4...4 {
                        let place = Place(x: Double(x), y: Double(y), z: Double(z))
                        #expect((shared?.contains(place) ?? false) == (first.contains(place) && second.contains(place)))
                    }
                }
            }
            let moved = Self.shifted(first, by: shift).intersection(Self.shifted(second, by: shift))
            #expect(moved == shared.map { Self.shifted($0, by: shift) })
        }
    }

    @Test func `Touching boxes share a face and boxes apart share nothing`() {
        let beside = Self.shifted(Self.unit, by: Place(x: 1, y: 0, z: 0))
        #expect(Self.unit.intersection(beside) == Box(lower: Place(x: 1, y: 0, z: 0), upper: Place(x: 1, y: 1, z: 1)))
        #expect(Self.unit.intersection(Self.shifted(Self.unit, by: Place(x: 2, y: 0, z: 0))) == nil)
    }

    @Test func `A box holds its own surface and each box inside it`() {
        #expect(Self.unit.contains(Place(x: 1, y: 0, z: 1)))
        #expect(!Self.unit.contains(Place(x: 1, y: 0, z: 1.5)))
        #expect(Self.unit.contains(Self.unit))
        #expect(!Self.unit.contains(Self.unit.grown(by: 1)))
    }

    @Test func `A grown box holds the box and reaches the margin past each face`() {
        let grown = Self.unit.grown(by: 0.5)
        #expect(grown.contains(Self.unit))
        #expect(grown == Box(lower: Place(x: -0.5, y: -0.5, z: -0.5), upper: Place(x: 1.5, y: 1.5, z: 1.5)))
        #expect(Self.unit.grown(by: 0) == Self.unit)
    }
}
