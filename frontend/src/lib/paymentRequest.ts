import { useRef } from 'react'

// Preserve request identity on retries; changed form data starts a new operation.
export function usePaymentRequest() {
  const last = useRef({payload: '', key: ''})
  return (payload: unknown) => {
    const body = JSON.stringify(payload)
    if (last.current.payload !== body) last.current = {payload: body, key: crypto.randomUUID()}
    return {method: 'POST', body, headers: {'Idempotency-Key': last.current.key}}
  }
}
