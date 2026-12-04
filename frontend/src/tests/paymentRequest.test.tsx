import { renderHook } from '@testing-library/react'
import { describe, expect, it } from 'vitest'
import { usePaymentRequest } from '../lib/paymentRequest'

describe('Payment retries', () => {
  it('preserves identity for retries and changes it when payment input changes', () => {
    const {result, rerender} = renderHook(() => usePaymentRequest())
    const first = result.current({amount_paid: '100.25', membership_id: 7})
    rerender()
    const retry = result.current({amount_paid: '100.25', membership_id: 7})
    expect(retry.headers['Idempotency-Key']).toBe(first.headers['Idempotency-Key'])
    expect(result.current({amount_paid: '200.25', membership_id: 7}).headers['Idempotency-Key']).not.toBe(first.headers['Idempotency-Key'])
  })
})
