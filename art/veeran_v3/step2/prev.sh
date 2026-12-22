/usr/bin/python3 paint.py head & /usr/bin/python3 paint.py body; wait; bash go.sh finish.py -- $1
montage r_face.png r_faceq.png r_faces.png r_facebk.png -tile 4x -geometry 600x600+3+3 ../shots/a.png
[ -z "$1" ] && montage r_bf.png r_bs.png r_bb.png r_bq.png -tile 4x -geometry 600x900+3+3 ../shots/b.png && magick ../shots/a.png ../shots/b.png -append ../shots/r.png || cp ../shots/a.png ../shots/r.png
