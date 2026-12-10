module SmokeTest exposing (suite)

import Expect
import Test exposing (Test)


suite : Test
suite =
    Test.test "arithmetic still works" <|
        \_ -> Expect.equal 4 (2 + 2)
