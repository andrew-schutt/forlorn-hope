module Game.Level exposing (Lane, Level, TowerSite, laneAt, laneTiles, level)

{-| The fixed level: where the lanes run, where the keep stands, and where the
defenders' towers are. This is data, not rules.
-}

import Game.Board exposing (Tile)


type alias Level =
    { lanes : List Lane
    , keep : List Tile
    , towers : List TowerSite
    }


{-| A lane is a path from the spawn edge to the keep, written as the tiles
where it starts, turns and ends. Each leg between two waypoints must be a
straight row or column.
-}
type alias Lane =
    { id : Int
    , name : String
    , waypoints : List Tile
    }


type alias TowerSite =
    { tile : Tile }


level : Level
level =
    { lanes =
        [ { id = 0, name = "North", waypoints = [ ( 0, 7 ), ( 8, 7 ), ( 8, 5 ), ( 13, 5 ) ] }
        , { id = 1, name = "South", waypoints = [ ( 0, 1 ), ( 5, 1 ), ( 5, 3 ), ( 13, 3 ) ] }
        ]
    , keep = [ ( 14, 3 ), ( 14, 4 ), ( 14, 5 ) ]
    , towers =
        [ { tile = ( 3, 6 ) }
        , { tile = ( 3, 2 ) }
        , { tile = ( 7, 4 ) }
        , { tile = ( 10, 4 ) }
        , { tile = ( 11, 6 ) }
        , { tile = ( 11, 2 ) }
        ]
    }


{-| Every tile a lane covers, in walking order from spawn to keep.
-}
laneTiles : Lane -> List Tile
laneTiles lane =
    case lane.waypoints of
        first :: rest ->
            first :: List.concat (List.map2 legAfter (first :: rest) rest)

        [] ->
            []


{-| The tiles of one straight leg, excluding its start tile.
-}
legAfter : Tile -> Tile -> List Tile
legAfter ( c1, r1 ) ( c2, r2 ) =
    let
        steps : Int
        steps =
            max (abs (c2 - c1)) (abs (r2 - r1))
    in
    List.range 1 steps
        |> List.map (\i -> ( c1 + i * sign (c2 - c1), r1 + i * sign (r2 - r1) ))


sign : Int -> Int
sign n =
    if n > 0 then
        1

    else if n < 0 then
        -1

    else
        0


{-| The lane covering a tile, if any.
-}
laneAt : Tile -> Maybe Lane
laneAt tile =
    level.lanes
        |> List.filter (\lane -> List.member tile (laneTiles lane))
        |> List.head
