module Game.Board exposing (Size, Tile, allTiles, contains, isNeighbor, tileAt, tileCenter)

{-| The board: a flat grid of square tiles, one meter on a side. Each level
says how big its board is.

Tile `{ column, row }` covers the world square from `( column, row )` to
`( column + 1, row + 1 )` meters. Column 0 is the
west edge. Each level puts its keep where it likes, and its lanes may start on
any edge; most levels run from the west edge to a keep on the east.

-}

import Game.World exposing (WorldCoordinates)
import Length exposing (Meters)
import Point2d exposing (Point2d)


{-| A tile coordinate. A record, so a column can't be mistaken for a row,
or a tile for any other pair of numbers. (Records can't be `Dict` keys;
nothing keys on tiles.)
-}
type alias Tile =
    { column : Int
    , row : Int
    }


{-| How many tiles the board has across (columns, west to east) and up
(rows, south to north).
-}
type alias Size =
    { columns : Int
    , rows : Int
    }


{-| Every tile on the board, row by row.
-}
allTiles : Size -> List Tile
allTiles size =
    List.range 0 (size.rows - 1)
        |> List.concatMap (\row -> List.range 0 (size.columns - 1) |> List.map (\column -> { column = column, row = row }))


contains : Size -> Tile -> Bool
contains size { column, row } =
    column >= 0 && column < size.columns && row >= 0 && row < size.rows


{-| Whether two tiles share an edge.
-}
isNeighbor : Tile -> Tile -> Bool
isNeighbor one other =
    abs (one.column - other.column) + abs (one.row - other.row) == 1


{-| The world position of a tile's center, on the ground.
-}
tileCenter : Tile -> Point2d Meters WorldCoordinates
tileCenter { column, row } =
    Point2d.meters (toFloat column + 0.5) (toFloat row + 0.5)


{-| The tile under a ground point, or `Nothing` if the point is off the board.
A tile includes its west and south edges, not its east and north edges.
-}
tileAt : Size -> Point2d Meters WorldCoordinates -> Maybe Tile
tileAt size point =
    let
        { x, y } =
            Point2d.toMeters point

        column : Int
        column =
            floor x

        row : Int
        row =
            floor y
    in
    if x >= 0 && y >= 0 && contains size { column = column, row = row } then
        Just { column = column, row = row }

    else
        Nothing
