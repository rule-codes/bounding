extension Bounding.Hierarchy {
    @usableFromInline
    struct Item {
        @usableFromInline
        let number: Int
        @usableFromInline
        let box: Bounding.Box<Scalar>
        @usableFromInline
        let centre: Vector<3, Scalar>

        @inlinable
        init(number: Int, box: Bounding.Box<Scalar>) {
            self.number = number
            self.box = box
            self.centre = box.centre
        }
    }
}
