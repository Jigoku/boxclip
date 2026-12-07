#!/bin/sh
# SPDX-License-Identifier: GPL-3.0-or-later
# Copyright (C) 2016 - 2026 Ricky K. Thomson and the Boxclip development team
#copy locally saved maps into the src folder
#used for updating the default builtin maps for release

for f in ~/.local/share/love/boxclip/maps/*.lua; do echo ${f} && cp ${f} ./src/maps/ ; done
