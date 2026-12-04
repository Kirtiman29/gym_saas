import { useEffect, useState } from 'react'
import type { ImgHTMLAttributes } from 'react'
import { api } from '../lib/api'

export default function PrivateImage({src, alt = '', ...props}: ImgHTMLAttributes<HTMLImageElement>) {
  const [image, setImage] = useState<{source: string; url: string} | null>(null)
  useEffect(() => {
    let alive = true
    let objectUrl = ''
    setImage(null)
    if (!src?.startsWith('/api/v1/uploads/members/')) return
    api.request<Blob>(src.slice('/api/v1'.length)).then(blob => {
      if (!alive) return
      objectUrl = URL.createObjectURL(blob)
      setImage({source: src, url: objectUrl})
    }).catch(() => {})
    return () => { alive = false; if (objectUrl) URL.revokeObjectURL(objectUrl) }
  }, [src])
  return image && image.source === src ? <img {...props} src={image.url} alt={alt} /> : <span className={props.className} style={props.style} role="img" aria-label={alt || 'Member photo'}>•</span>
}
