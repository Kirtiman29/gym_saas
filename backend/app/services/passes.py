import base64
from datetime import timedelta, timezone

import jwt
import qrcode
from fastapi import HTTPException

from app.core.config import settings
from app.core.security import utcnow


def create_pass(gym_id, member_id):
    token = jwt.encode({
        "gym": gym_id, "member": member_id,
        "exp": utcnow().replace(tzinfo=timezone.utc) + timedelta(minutes=15),
        "iss": settings.JWT_ISSUER, "aud": "gym-attendance",
    }, settings.JWT_SECRET.get_secret_value(), algorithm="HS256")
    payload = "AURUM:" + token
    qr = qrcode.QRCode(border=4, error_correction=qrcode.constants.ERROR_CORRECT_M)
    qr.add_data(payload)
    qr.make(fit=True)
    matrix = qr.get_matrix()
    size = len(matrix)
    cells = ''.join(f'<rect x="{x}" y="{y}" width="1" height="1"/>'
                    for y, row in enumerate(matrix) for x, dark in enumerate(row) if dark)
    svg = f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 {size} {size}" shape-rendering="crispEdges"><rect width="100%" height="100%" fill="white"/><g fill="black">{cells}</g></svg>'
    return payload, "data:image/svg+xml;base64," + base64.b64encode(svg.encode()).decode()


def read_pass(payload, gym_id):
    try:
        if not payload.startswith("AURUM:"):
            raise ValueError()
        claims = jwt.decode(payload[6:], settings.JWT_SECRET.get_secret_value(), algorithms=["HS256"],
                            issuer=settings.JWT_ISSUER, audience="gym-attendance",
                            options={"require": ["gym", "member", "exp", "iss", "aud"]})
        if claims["gym"] != gym_id or not isinstance(claims["member"], int):
            raise ValueError()
        return claims["member"]
    except (jwt.InvalidTokenError, ValueError, TypeError):
        raise HTTPException(400, "Invalid or expired QR pass; reopen the member pass") from None
