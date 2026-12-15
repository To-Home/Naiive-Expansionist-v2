# Showcase geometry data

## Earth samples

`earth_points.json` contains unit-sphere positions, a land flag, and an optional Mold disc radius. It is generated from a 6,400-sample Fibonacci distribution with reduced ocean density. All visible globe marks are runtime Mold primitives, not a map texture.

Land classification source: [Natural Earth 1:110m land](https://www.naturalearthdata.com/downloads/110m-physical-vectors/110m-land/), obtained from its [maintainer's GeoJSON repository](https://github.com/nvkelso/natural-earth-vector/blob/master/geojson/ne_110m_land.geojson). Natural Earth data is [public domain](https://www.naturalearthdata.com/about/terms-of-use/). Generated 2026-09-19.

Regenerate both language ports with `python3 tools/generate_showcase_earth.py /path/to/ne_110m_land.geojson` from the repository root. The generator uses 6,400 Fibonacci samples, keeps all land samples plus every third ocean sample, tests polygon holes, and rounds coordinates to six decimals. The checked-in result has 3,369 marks, including 1,841 land marks. Taiwan uses two representative 0.026-unit land dots with the northern dot marked by the same yellow site marker as the other places; coarse marks in its bounding box (with a 0.2-degree margin) are replaced to preserve the island silhouette and its separation from the mainland.

The yellow travel markers are Taipei, Tokyo, Osaka, New Chitose Airport (新千歲), Copenhagen, Singapore, New York, Munich (München), Xi’an (西安), New Delhi (新德里) and Leh. Selecting a destination reveals an arc ending at Taipei; selecting Taipei plays a 0.7-second upward hop and landing. Place names are internal data only, keeping the scene text-free. New Chitose uses the airport position documented by [Japan's transport ministry](https://www.mlit.go.jp/kisha/kisha06/12/121016/01.pdf).
