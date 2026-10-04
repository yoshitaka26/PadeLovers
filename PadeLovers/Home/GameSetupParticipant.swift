import Foundation

struct GameSetupParticipant: Identifiable {
    let id: Int
    let name: String
    let isMale: Bool
    var isSelected: Bool
}
