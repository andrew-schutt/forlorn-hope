module Game.Board exposing (Size, Tile, allTiles, contains, tileAt, tileCenter)

{-| The board: a flat grid of square tiles, one meter on a side. Each level
says how big its board is.

Tile `( column, row )` covers the world square from `( column, row )` to
`( column + 1, row + 1 )` meters. Column 0 is the attackers' spawn edge (west).
Each level puts its keep where it likes; today's level has it on the east
edge.

-}

import Game.World exposing (WorldCoordinates)
import Length exposing (Meters)
import Point2d exposing (Point2d)


{-| A tile coordinate: `( column, row )`. A plain tuple of `Int`s, so it can be
used as a `Dict` key.
-}
type alias Tile =
    ( Int, Int )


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
        |> List.concatMap (\row -> List.range 0 (size.columns - 1) |> List.map (\column -> ( column, row )))


contains : Size -> Tile -> Bool
contains size ( column, row ) =
    column >= 0 && column < size.columns && row >= 0 && row < size.rows


{-| The world position of a tile's center, on the ground.
-}
tileCenter : Tile -> Point2d Meters WorldCoordinates
tileCenter ( column, row ) =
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
    if x >= 0 && y >= 0 && contains size ( column, row ) then
        Just ( column, row )

    else
        Nothing
