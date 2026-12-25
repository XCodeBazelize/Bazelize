import StaticPacked
import StaticPlain

@main
struct StaticPrebuiltApp {
    static func main() {
        print(static_plain_answer() + static_packed_answer())
    }
}
