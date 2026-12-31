// Ink the exposed texels, including cutouts, without growing the footprint.
// Work on the PNG scanlines before compression. Keep the alpha mask intact.
module.exports = function contour(bytes,w,h,ink){
 const stride = 1+4*w
 for(let y=0;y<h;y++)for(let x=0;x<w;x++){
  const p = y*stride+1+x*4
  if(!bytes[p+3])continue
  if(!x||!y||x===w-1||y===h-1||!bytes[p-1]||!bytes[p+7]||!bytes[p-stride+3]||!bytes[p+stride+3]){
   const color = ink(bytes.readUIntBE(p,3),y)
   bytes.writeUIntBE(color,p,3)
  }
 }
}
