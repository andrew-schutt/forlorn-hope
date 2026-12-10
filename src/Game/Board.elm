module Game.Board exposing (Tile, allTiles, columns, rows)

{-| The board: a flat grid of square tiles, one meter on a side.

Tile `( column, row )` covers the world square from `( column, row )` to
`( column + 1, row + 1 )` meters. Column 0 is the attackers' spawn edge (west);
the last column is the keep's edge (east).

-}


{-| A tile coordinate: `( column, row )`. A plain tuple of `Int`s, so it can be
used as a `Dict` key.
-}
type alias Tile =
    ( Int, Int )


columns : Int
columns =
    15


rows : Int
rows =
    9


{-| Every tile on the board, row by row.
-}
allTiles : List Tile
allTiles =
    List.range 0 (rows - 1)
        |> List.concatMap (\row -> List.range 0 (columns - 1) |> List.map (\column -> ( column, row )))
