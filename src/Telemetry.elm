port module Telemetry exposing (Event, Prop(..), encode, send)

{-| What the player did, sent out of the game so `main.js` can pass it to
Rastro, the owner's observability tool (rastro-elm). `Main.telemetry`
decides which messages become events; this module only says what an event
is and how it leaves the app.

On the dev server `main.js` connects the port to Rastro. Anywhere else
nothing listens, and Elm drops what is sent.

The port is the game's second (hard rule 5): the owner approved it on
2026-12-16, choosing to report the player's own actions this way as well as
the page's clicks. See `docs/DECISIONS.md`.

-}

import Json.Encode as Encode


{-| One event: a fixed name, such as `level.won`, and its details. A
name never contains a level's name or anything else that varies; that goes
in `props`. rastro-elm drops a name with capitals or spaces in it.
-}
type alias Event =
    { name : String
    , props : List ( String, Prop )
    }


{-| A detail's value: rastro-elm accepts text, whole numbers and flags.
-}
type Prop
    = Text String
    | Whole Int
    | Flag Bool


port telemetry : Encode.Value -> Cmd msg


{-| Send each event through the port, in order.
-}
send : List Event -> Cmd msg
send events =
    Cmd.batch (List.map (encode >> telemetry) events)


{-| An event as `main.js` receives it: `{ name, props }`.

@test-helper: tests check the shape rastro-elm reads; the game sends
through `send`.

-}
encode : Event -> Encode.Value
encode event =
    Encode.object
        [ ( "name", Encode.string event.name )
        , ( "props", Encode.object (List.map (Tuple.mapSecond encodeProp) event.props) )
        ]


encodeProp : Prop -> Encode.Value
encodeProp prop =
    case prop of
        Text text ->
            Encode.string text

        Whole number ->
            Encode.int number

        Flag flag ->
            Encode.bool flag
