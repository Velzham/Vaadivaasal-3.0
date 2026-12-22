import Vision
import CoreImage
import Foundation
for n in ["front","side","back","q"] {
  let img=CIImage(contentsOf:URL(fileURLWithPath:"ref/\(n).png"))!
  let h=VNImageRequestHandler(ciImage:img); let r=VNGenerateForegroundInstanceMaskRequest(); try h.perform([r])
  guard let o=r.results?.first else {print("none",n);continue}
  let b=try o.generateMaskedImage(ofInstances:o.allInstances,from:h,croppedToInstancesExtent:false)
  try CIContext().writePNGRepresentation(of:CIImage(cvPixelBuffer:b),to:URL(fileURLWithPath:"ref/\(n)_cut.png"),format:.RGBA8,colorSpace:CGColorSpace(name:CGColorSpace.sRGB)!)
  print("ok",n)
}
