import Foundation

enum AmiiboSearchScope {
    case favourites, library
}

/// 검색 결과는 원래 목록 순서를 유지한다. 파일과 사진은 행을 그릴 때만 보관함에서 읽는다.
struct LibrarySearchResults {
    let term: String
    let games: [AmiiboGame]
    let tags: [AmiiboTag]

    var isEmpty: Bool { games.isEmpty && tags.isEmpty }
}

extension AmiiboLibrary {
    func search(_ query: String, in scope: AmiiboSearchScope) -> LibrarySearchResults {
        let term = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !term.isEmpty else { return LibrarySearchResults(term: term, games: [], tags: []) }

        switch scope {
        case .favourites:
            // 같은 파일을 쓰는 다른 폴더의 행이나 폴더 이름은 즐겨찾기 검색에 포함하지 않는다.
            return LibrarySearchResults(term: term, games: [],
                                        tags: favouriteTags.filter { $0.matchesSearch(term) })
        case .library:
            return LibrarySearchResults(term: term,
                                        games: games.filter { $0.matchesSearch(term) },
                                        tags: tags.filter { $0.matchesSearch(term) })
        }
    }
}
