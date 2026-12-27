import Bounding
import Testing

@Suite struct `Bounding.Hierarchy Overlap Tests` {
    static func box(_ x: Double, _ y: Double, _ z: Double, size: Double) -> Bounding.Box<Double> {
        Bounding.Box(lower: Vector([x, y, z]), upper: Vector([x + size, y + size, z + size]))
    }

    @Test
    func `boxes overlap where they share a point, a touching side included`() {
        let one = Self.box(0, 0, 0, size: 1)
        #expect(one.overlaps(Self.box(0.5, 0.5, 0.5, size: 1)))
        #expect(one.overlaps(Self.box(1, 1, 1, size: 1)))
        #expect(!one.overlaps(Self.box(1.1, 0, 0, size: 1)))
        #expect(!one.overlaps(Self.box(0, 1.1, 0, size: 1)))
        #expect(!one.overlaps(Self.box(0, 0, -1.1, size: 1)))
    }

    @Test
    func `every box that overlaps is among the candidates, each once`() {
        let boxes = (0..<216).map { (number: Int) -> Bounding.Box<Double> in
            let (x, y, z) = (number % 6, number / 6 % 6, number / 36)
            return Self.box(Double(x), Double(y), Double(z), size: 0.5)
        }
        let hierarchy = Bounding.Hierarchy(boxes)
        for query in [Self.box(1, 1, 1, size: 2), Self.box(0.6, 0, 0, size: 0.3), Self.box(9, 9, 9, size: 1), Self.box(-1, -1, -1, size: 9)] {
            let found = hierarchy.candidates(overlapping: query)
            #expect(Set(found).count == found.count)
            let expected = boxes.indices.filter { boxes[$0].overlaps(query) }
            #expect(Set(found).isSuperset(of: expected))
        }
        #expect(hierarchy.candidates(overlapping: Self.box(9, 9, 9, size: 1)).isEmpty)
        #expect(Bounding.Hierarchy<Double>([]).candidates(overlapping: Self.box(0, 0, 0, size: 1)).isEmpty)
    }

    @Test
    func `candidates come leaf by leaf from the far end of the tree, and in the leaf's order within one`() {
        let boxes = [100.0, 0, 103, 3, 106, 109, 6].map { Self.box($0, 0, 0, size: 1) }
        let hierarchy = Bounding.Hierarchy(boxes)
        let (near, far) = (hierarchy.order.prefix(3), hierarchy.order.suffix(4))
        #expect(hierarchy.candidates(overlapping: Self.box(0, 0, 0, size: 200)) == Array(far + near))
    }
}
