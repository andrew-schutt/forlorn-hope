module Game.Level exposing
    ( Heading(..)
    , Keep
    , Lane
    , Level
    , TowerSite
    , keepTiles
    , laneAt
    , laneTiles
    , level
    )

{-| The fixed level: where the lanes run, where the keep stands, and where the
defenders' towers are. This is data, not rules.
-}

import Game.Board exposing (Tile)


type alias Level =
    { lanes : List Lane
    , keep : Keep
    , towers : List TowerSite
    }


{-| A lane is a path from its spawn tile, `start`, to the keep. It is written
as straight legs, each a compass heading and a number of tiles, so a lane
cannot contain a diagonal step.
-}
type alias Lane =
    { name : String
    , start : Tile
    , legs : List ( Heading, Int )
    }


type Heading
    = North
    | East
    | South
    | West


{-| The keep is a rectangle of tiles, from its south-west to its north-east
corner tile (both included).
-}
type alias Keep =
    { southWest : Tile
    , northEast : Tile
    }


type alias TowerSite =
    { tile : Tile }


level : Level
level =
    { lanes =
        [ { name = "North", start = ( 0, 7 ), legs = [ ( East, 8 ), ( South, 2 ), ( East, 5 ) ] }
        , { name = "South", start = ( 0, 1 ), legs = [ ( East, 5 ), ( North, 2 ), ( East, 8 ) ] }
        ]
    , keep = { southWest = ( 14, 3 ), northEast = ( 14, 5 ) }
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
    List.foldl
        (\( heading, count ) ( current, tiles ) ->
            let
                leg : List Tile
                leg =
                    List.range 1 count |> List.map (\i -> move heading i current)
            in
            ( List.foldl (\tile _ -> tile) current leg, tiles ++ leg )
        )
        ( lane.start, [ lane.start ] )
        lane.legs
        |> Tuple.second


move : Heading -> Int -> Tile -> Tile
move heading distance ( column, row ) =
    case heading of
        North ->
            ( column, row + distance )

        East ->
            ( column + distance, row )

        South ->
            ( column, row - distance )

        West ->
            ( column - distance, row )


{-| The lane covering a tile, if any.
-}
laneAt : Tile -> Maybe Lane
laneAt tile =
    level.lanes
        |> List.filter (\lane -> List.member tile (laneTiles lane))
        |> List.head


keepTiles : List Tile
keepTiles =
    let
        ( c1, r1 ) =
            level.keep.southWest

        ( c2, r2 ) =
            level.keep.northEast
    in
    List.range r1 r2
        |> List.concatMap (\row -> List.range c1 c2 |> List.map (\column -> ( column, row )))
