module Game.Level exposing
    ( Heading(..)
    , Keep
    , Lane
    , Level
    , TowerSite
    , keepTiles
    , laneAt
    , laneLength
    , laneTiles
    , level
    , pointOnLane
    )

{-| The fixed level: where the lanes run, where the keep stands, and where the
defenders' towers are. This is data, not rules.
-}

import Game.Board as Board exposing (Tile)
import Game.World exposing (WorldCoordinates)
import Length exposing (Length, Meters)
import LineSegment2d exposing (LineSegment2d)
import Point2d exposing (Point2d)
import Polyline2d exposing (Polyline2d)
import Quantity


type alias Level =
    { lanes : List Lane
    , keep : Keep
    , keepHp : Int
    , budget : Int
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
    , keepHp = 120
    , budget = 200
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


{-| The lane of the given level covering a tile, if any.
-}
laneAt : Level -> Tile -> Maybe Lane
laneAt givenLevel tile =
    givenLevel.lanes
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


{-| The path units walk along a lane: from tile center to tile center, through
the start tile and the tile at the end of every leg.
-}
lanePath : Lane -> Polyline2d Meters WorldCoordinates
lanePath lane =
    lane.legs
        |> List.foldl (\( heading, count ) corners -> move heading count (List.head corners |> Maybe.withDefault lane.start) :: corners) [ lane.start ]
        |> List.reverse
        |> List.map Board.tileCenter
        |> Polyline2d.fromVertices


laneLength : Lane -> Length
laneLength lane =
    Polyline2d.length (lanePath lane)


{-| The point a given distance along a lane's path. Distances before the
start or past the end are clamped to the path's ends.
-}
pointOnLane : Lane -> Length -> Point2d Meters WorldCoordinates
pointOnLane lane distance =
    let
        path : Polyline2d Meters WorldCoordinates
        path =
            lanePath lane

        walk : Length -> List (LineSegment2d Meters WorldCoordinates) -> Point2d Meters WorldCoordinates
        walk remaining segments =
            case segments of
                [] ->
                    List.reverse (Polyline2d.vertices path)
                        |> List.head
                        |> Maybe.withDefault Point2d.origin

                [ last ] ->
                    LineSegment2d.interpolate last (fractionOf last remaining)

                segment :: rest ->
                    if remaining |> Quantity.lessThanOrEqualTo (LineSegment2d.length segment) then
                        LineSegment2d.interpolate segment (fractionOf segment remaining)

                    else
                        walk (remaining |> Quantity.minus (LineSegment2d.length segment)) rest
    in
    walk (Quantity.max Quantity.zero distance) (Polyline2d.segments path)


fractionOf : LineSegment2d Meters WorldCoordinates -> Length -> Float
fractionOf segment distance =
    let
        segmentLength : Length
        segmentLength =
            LineSegment2d.length segment
    in
    if segmentLength |> Quantity.greaterThanZero then
        clamp 0 1 (Quantity.ratio distance segmentLength)

    else
        0
