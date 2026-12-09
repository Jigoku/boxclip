#!/bin/sh
# SPDX-License-Identifier: Zlib
# Copyright (C) 2015 - 2026 Ricky Thomson and the Boxclip development team
for i in *.wav; do ffmpeg -i $i ${i%.wav}.ogg && rm $i; done

