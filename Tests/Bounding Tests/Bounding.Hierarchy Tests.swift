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
            #expect(box.entry(from: Vector([2, 0.5, -2]), inverse: inverse) == nil)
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
    }
}
