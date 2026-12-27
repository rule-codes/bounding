import Bounding
import Testing

typealias Hierarchy = Bounding.Hierarchy<Double>

struct Sphere {
    let centre: Vector<3, Double>
    let radius: Double

    var box: Bounding.Box<Double> {
        Bounding.Box<Double>(lower: centre - Vector(repeating: radius), upper: centre + Vector(repeating: radius))
    }

    func hit(from origin: Vector<3, Double>, along direction: Vector<3, Double>) -> Double? {
        let offset = origin - centre
        let b = offset.dot(direction)
        let c = offset.dot(offset) - radius * radius
        let discriminant = b * b - c
        guard discriminant >= 0 else { return nil }
        let root = discriminant.squareRoot()
        let near = -b - root
        if near > 0 { return near }
        let far = -b + root
        return far > 0 ? far : nil
    }
}

struct Lattice: RandomNumberGenerator {
    var state: UInt64
    mutating func next() -> UInt64 {
        state = state &* 6_364_136_223_846_793_005 &+ 1_442_695_040_888_963_407
        return state
    }
}

enum `Bounding.Hierarchy Tests` {}

extension `Bounding.Hierarchy Tests` {
    @Suite
    struct Nearest {
        @Test
        func `the nearest hit is the nearest of all primitives`() throws {
            var random = Lattice(state: 7)
            let spheres = (0..<500).map { _ in
                Sphere(
                    centre: Vector([Double.random(in: -10...10, using: &random), Double.random(in: -10...10, using: &random), Double.random(in: -10...10, using: &random)]),
                    radius: Double.random(in: 0.05...0.6, using: &random)
                )
            }
            let hierarchy = Hierarchy(spheres.map(\.box))
            var found = 0
            for _ in 0..<400 {
                let origin = Vector<3, Double>([Double.random(in: -12...12, using: &random), Double.random(in: -12...12, using: &random), -15])
                let direction = try Vector<3, Double>([Double.random(in: -0.4...0.4, using: &random), Double.random(in: -0.4...0.4, using: &random), 1]).normalized
                let all = spheres.enumerated().compactMap { index, sphere in sphere.hit(from: origin, along: direction).map { (index, $0) } }.min { $0.1 < $1.1 }
                let nearest = hierarchy.nearest(from: origin, along: direction) { index, _ in spheres[index].hit(from: origin, along: direction) }
                #expect(nearest?.primitive == all?.0)
                #expect(nearest?.distance == all?.1)
                if nearest != nil { found += 1 }
            }
            #expect(found > 20)
        }

        @Test
        func `a limit hides what lies beyond it`() {
            let sphere = Sphere(centre: Vector([0, 0, 5]), radius: 1)
            let hierarchy = Hierarchy([sphere.box])
            let origin = Vector<3, Double>.zero
            let direction = Vector<3, Double>([0, 0, 1])
            #expect(hierarchy.nearest(from: origin, along: direction) { _, _ in sphere.hit(from: origin, along: direction) }?.distance == 4)
            #expect(hierarchy.nearest(from: origin, along: direction, before: 3) { _, _ in sphere.hit(from: origin, along: direction) } == nil)
        }

        @Test
        func `the walk read through readers gives the nearest hit, or the limit when nothing is hit`() {
            let sphere = Sphere(centre: Vector([0, 0, 5]), radius: 1)
            let hierarchy = Hierarchy([sphere.box])
            let origin = Vector<3, Double>.zero
            let inverse = Vector<3, Double>([.infinity, .infinity, 1])
            func node(_ index: Int) -> (first: Int, count: Int) {
                hierarchy.nodes[index].count > 0 ? (hierarchy.nodes[index].first, hierarchy.nodes[index].count) : (hierarchy.nodes[index].second, 0)
            }
            let hit = Hierarchy.walk(from: 0, origin: origin, inverse: inverse, box: { hierarchy.nodes[$0].box }, node: node, hit: { _, _ in 4 })
            #expect(hit == 4)
            let missed = Hierarchy.walk(from: 0, origin: origin, inverse: inverse, before: 9, box: { hierarchy.nodes[$0].box }, node: node, hit: { _, _ in nil })
            #expect(missed == 9)
        }

        @Test
        func `a ray along an axis through a box's face still finds it`() {
            let box = Bounding.Box<Double>(lower: Vector([0, 0, 0]), upper: Vector([1, 1, 1]))
            let inverse = Vector<3, Double>([1 / 0.0, 1 / 0.0, 1])
            #expect(box.entry(from: Vector([0, 0.5, -2]), inverse: inverse) == 2)
            #expect(box.entry(from: Vector([1, 0.5, -2]), inverse: inverse) == 2)
            #expect(box.entry(from: Vector([2, 0.5, -2]), inverse: inverse) == nil)
        }

        @Test
        func `a box without depth is entered where the ray crosses it`() {
            let flat = Bounding.Box<Double>(lower: Vector([0, 0, 3]), upper: Vector([1, 1, 3]))
            #expect(flat.entry(from: Vector([0.5, 0.5, 1]), inverse: Vector([.infinity, .infinity, 1])) == 2)
        }

        @Test
        func `of primitives met at one distance the first tried is the nearest`() {
            let box = Bounding.Box<Double>(lower: Vector([0, 0, 1]), upper: Vector([1, 1, 2]))
            let nearest = Hierarchy([box, box]).nearest(from: .zero, along: Vector([0, 0, 1])) { _, _ in 1 }
            #expect(nearest?.primitive == 0)
            #expect(nearest?.distance == 1)
        }

        @Test
        func `what is entered only at the limit is not tried`() {
            let boxes = [1.0, 3].map { Bounding.Box<Double>(lower: Vector([0, 0, $0]), upper: Vector([1, 1, $0 + 1])) }
            let around = boxes[0].union(boxes[1])
            let inverse = Vector<3, Double>([.infinity, .infinity, 1])
            func tried(before limit: Double, hit: Double) -> [Int] {
                var tried: [Int] = []
                Hierarchy.walk(
                    from: 0,
                    origin: .zero,
                    inverse: inverse,
                    before: limit,
                    box: { $0 == 0 ? around : boxes[$0 - 1] },
                    node: { $0 == 0 ? (2, 0) : ($0 - 1, 1) },
                    hit: { position, _ in
                        tried.append(position)
                        return hit
                    }
                )
                return tried
            }
            #expect(tried(before: 1, hit: 1).isEmpty)
            #expect(tried(before: 3, hit: 3) == [0])
            #expect(tried(before: 9, hit: 3) == [0])
            #expect(tried(before: 9, hit: 3.5) == [0, 1])
        }

        @Test
        func `every primitive of a row that doubles in distance is found`() {
            let boxes = (-500..<500).map { (power: Int) -> Bounding.Box<Double> in
                let near = Double(sign: .plus, exponent: power, significand: 1)
                return Bounding.Box(lower: Vector([near, 0, 0]), upper: Vector([near * 1.25, near, near]))
            }
            let hierarchy = Hierarchy(boxes)
            for (wanted, box) in boxes.enumerated() {
                let nearest = hierarchy.nearest(from: .zero, along: Vector([1, 0, 0])) { primitive, _ in primitive == wanted ? box.lower[0] : nil }
                #expect(nearest?.primitive == wanted)
            }
        }

        @Test
        func `no primitives find nothing`() {
            #expect(Hierarchy([]).nearest(from: .zero, along: Vector([0, 0, 1])) { _, _ in 1 } == nil)
        }
    }
}

extension `Bounding.Hierarchy Tests` {
    @Suite
    struct Splitting {
        static func unit(at corner: Vector<3, Double>, size: Double) -> Bounding.Box<Double> {
            Bounding.Box(lower: corner, upper: corner + Vector(repeating: size))
        }

        static func expectLeaves(_ hierarchy: Hierarchy, over count: Int) {
            #expect(hierarchy.order.sorted() == Array(0..<count))
            let leaves = hierarchy.nodes.filter { $0.count > 0 }
            #expect(leaves.allSatisfy { $0.count <= 4 })
            #expect(leaves.reduce(0) { $0 + $1.count } == count)
        }

        @Test
        func `a box around points reaches the extremes on every axis`() {
            let box = Bounding.Box<Double>(around: Vector([1, 5, -2]), Vector([-3, 2, 4]), Vector([0, 9, 0]))
            #expect(box == Bounding.Box<Double>(lower: Vector([-3, 2, -2]), upper: Vector([1, 9, 4])))
        }

        @Test
        func `primitives that differ only in depth are still split into leaves`() {
            let boxes = (0..<20).map { Self.unit(at: Vector([0, 0, Double($0) * 3]), size: 1) }
            Self.expectLeaves(Hierarchy(boxes), over: 20)
        }

        @Test
        func `primitives so far apart that their area overflows are split at the median`() {
            let boxes = (0..<20).map { Self.unit(at: Vector([Double($0) * 1e200, Double($0) * 1e200, 0]), size: 1) }
            Self.expectLeaves(Hierarchy(boxes), over: 20)
        }

        @Test
        func `a box around one point is that point`() {
            let point = Vector<3, Double>([1, 5, -2])
            #expect(Bounding.Box<Double>(around: point) == Bounding.Box<Double>(lower: point, upper: point))
        }

        @Test
        func `up to four primitives stay in one leaf, and five are split`() {
            let boxes = (0..<5).map { Self.unit(at: Vector([Double($0) * 3, 0, 0]), size: 1) }
            #expect(Hierarchy(Array(boxes.prefix(4))).nodes.map(\.count) == [4])
            let split = Hierarchy(boxes)
            #expect(split.nodes.count == 3)
            Self.expectLeaves(split, over: 5)
        }

        @Test
        func `primitives around one centre stay in one leaf`() {
            let boxes = (1...6).map { Bounding.Box<Double>(lower: Vector(repeating: -Double($0)), upper: Vector(repeating: Double($0))) }
            let nodes = Hierarchy(boxes).nodes
            #expect(nodes.map(\.count) == [6])
            #expect(nodes.map(\.box) == [boxes[5]])
        }

        @Test(arguments: 0..<3)
        func `primitives are parted at the gap between their groups, on any axis`(axis: Int) {
            let boxes = [100.0, 0, 103, 3, 9, 6].map { (place: Double) -> Bounding.Box<Double> in
                var corner = Vector<3, Double>.zero
                corner.components[axis] = place
                return Self.unit(at: corner, size: 1)
            }
            let hierarchy = Hierarchy(boxes)
            #expect(hierarchy.nodes.map(\.first) == [0, 0, 4])
            #expect(hierarchy.nodes.map(\.count) == [0, 4, 2])
            #expect(hierarchy.nodes[0].second == 2)
            #expect(Set(hierarchy.order.prefix(4)) == [1, 3, 4, 5])
            #expect(hierarchy.nodes[1].box == boxes[1].union(boxes[4]))
            #expect(hierarchy.nodes[2].box == boxes[0].union(boxes[2]))
        }

        @Test(arguments: 0..<3)
        func `primitives whose area overflows are split at the median of the longest axis`(axis: Int) {
            let places = (0..<20).map { $0 * 7 % 20 }
            let boxes = places.map { (place: Int) -> Bounding.Box<Double> in
                var corner = Vector<3, Double>(repeating: Double(place))
                corner.components[axis] = Double(place) * 1e200
                return Self.unit(at: corner, size: 1e200)
            }
            let hierarchy = Hierarchy(boxes)
            Self.expectLeaves(hierarchy, over: 20)
            #expect(hierarchy.nodes[hierarchy.nodes[0].second].box.lower.components[axis] == 10 * 1e200)
            #expect(Set(hierarchy.order.prefix(10).map { places[$0] }) == Set(0..<10))
        }

        @Test
        func `boxes without a finite centre leave every other box to be found`() {
            let boxes = (0..<20).map { Self.unit(at: Vector([Double($0) * 3, 0, 0]), size: 1) }
            let largest = Double.greatestFiniteMagnitude
            let odd = [
                Bounding.Box<Double>(lower: Vector(repeating: .nan), upper: Vector(repeating: .nan)),
                Bounding.Box<Double>(lower: Vector(repeating: -.infinity), upper: Vector(repeating: .infinity)),
                Bounding.Box<Double>(lower: Vector(repeating: largest), upper: Vector(repeating: largest)),
                Bounding.Box<Double>(lower: Vector(repeating: -largest / 2), upper: Vector(repeating: -largest / 2)),
                Bounding.Box<Double>(lower: Vector(repeating: .infinity), upper: Vector(repeating: .infinity)),
            ]
            for mixed in odd.map({ [$0] + boxes }) + odd.map({ boxes + [$0] }) + [odd + boxes] {
                let hierarchy = Hierarchy(mixed)
                #expect(hierarchy.order.sorted() == Array(mixed.indices))
                for box in boxes {
                    let found = hierarchy.candidates(overlapping: box)
                    #expect(mixed.indices.allSatisfy { !mixed[$0].overlaps(box) || found.contains($0) })
                }
            }
        }
    }
}
