#!/usr/bin/env bash
# Chrome for the browser scripts on GitHub's Ubuntu runners, which don't
# allow Chrome's sandbox (it needs user namespaces that Ubuntu 24.04
# restricts). Only CI uses this; locally the scripts start Chrome as is.
exec google-chrome --no-sandbox "$@"
