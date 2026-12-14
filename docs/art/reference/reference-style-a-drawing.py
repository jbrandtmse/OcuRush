# Direction A: flat cut-paper. Every shape here is original and written by hand as SVG.
import math

SH = ' filter="url(#a-sh)"'
FONT = "system-ui,-apple-system,'Segoe UI',Roboto,Helvetica,Arial,sans-serif"

NAVY = '#112C44'
DEEP = '#0C2034'
WALL = '#1B3C5B'
SNOW = '#EEF4FB'
WARM = '#FFD27A'
RED = '#D9483B'
GOLD = '#F2B632'
BULBS = ['#FFE7A0', '#E9573F', '#58C08A', '#F6B73C']


def f(x):
    s = ('%.2f' % x).rstrip('0').rstrip('.')
    return '0' if s in ('-0', '') else s


def defs():
    return (
        '<svg width="0" height="0" style="position:absolute" aria-hidden="true" focusable="false"><defs>'
        '<filter id="a-sh" x="-20%" y="-20%" width="140%" height="150%" color-interpolation-filters="sRGB">'
        '<feDropShadow dx="0" dy="1.5" stdDeviation="1.3" flood-color="#020A14" flood-opacity=".5"/></filter>'
        '<filter id="a-sh-b" x="-20%" y="-30%" width="140%" height="180%" color-interpolation-filters="sRGB">'
        '<feDropShadow dx="0" dy="3" stdDeviation="2.4" flood-color="#020A14" flood-opacity=".55"/></filter>'
        '<filter id="a-blur8" x="-60%" y="-60%" width="220%" height="220%"><feGaussianBlur stdDeviation="8"/></filter>'
        '<filter id="a-blur3" x="-80%" y="-80%" width="260%" height="260%"><feGaussianBlur stdDeviation="2.6"/></filter>'
        '<pattern id="a-cane" patternUnits="userSpaceOnUse" width="15" height="15" patternTransform="rotate(-38)">'
        '<rect width="15" height="15" fill="#FBFDFF"/><rect width="15" height="6.5" fill="#D9483B"/></pattern>'
        '<pattern id="a-haz" patternUnits="userSpaceOnUse" width="7" height="7" patternTransform="rotate(-45)">'
        '<rect width="7" height="7" fill="#F2B632"/><rect width="3.5" height="7" fill="#14202B"/></pattern>'
        '<pattern id="a-weave" patternUnits="userSpaceOnUse" width="12" height="10">'
        '<rect width="12" height="10" fill="#C98F52"/><rect width="6" height="5" fill="#B57A3E"/><rect x="6" y="5" width="6" height="5" fill="#B57A3E"/></pattern>'
        '</defs></svg>'
    )


# ---------- helpers ----------

def rings(cx, cy, table):
    """The sky as a paper light box: each darker sheet has a round hole cut in it and sits on top of the lighter one."""
    out = []
    for r, c in table:
        out.append('<path%s fill="%s" fill-rule="evenodd" d="M-30-30H510V330H-30Z M%d %da%d %d 0 1 0 %d 0a%d %d 0 1 0 %d 0Z"/>'
                   % (SH, c, cx - r, cy, r, r, 2 * r, r, r, -2 * r))
    return ''.join(out)


def sparkle(x, y, r):
    k = r * 0.26
    return 'M%s %sL%s %sL%s %sL%s %sL%s %sL%s %sL%s %sL%s %sZ' % (
        f(x), f(y - r), f(x + k), f(y - k), f(x + r), f(y), f(x + k), f(y + k),
        f(x), f(y + r), f(x - k), f(y + k), f(x - r), f(y), f(x - k), f(y - k))


def pine(cx, base, h, w, tiers, col, col2, snow='#EEF4FB', trunk='#2A1B14', lean=0.0):
    """A pine cut from stacked paper tiers, each with a toothed lower edge and a cap of snow."""
    out = ['<rect x="%s" y="%s" width="%s" height="%s" fill="%s"/>' % (f(cx - w * 0.045), f(base - h * 0.1), f(w * 0.09), f(h * 0.1), trunk)]
    H = h * 0.94
    th = H / (1 + (tiers - 1) * 0.5)
    for i in range(tiers):
        bot = base - h * 0.06 - i * 0.5 * th
        top = bot - th
        half = (w / 2) * (1 - 0.7 * i / max(1, tiers - 1))
        ax = cx + lean * (i + 1)
        d = th * 0.13
        pts = [(1, 0), (0.64, -d), (0.34, d * 0.2), (0.02, -d * 0.8), (-0.3, d * 0.2), (-0.62, -d), (-1, 0)]
        p = 'M%s %sQ%s %s %s %s' % (f(ax), f(top), f(ax + half * 0.3), f(top + th * 0.62), f(ax + half), f(bot))
        for px, py in pts[1:]:
            p += 'L%s %s' % (f(ax + half * px), f(bot + py))
        p += 'Q%s %s %s %sZ' % (f(ax - half * 0.3), f(top + th * 0.62), f(ax), f(top))
        c = col if i % 2 == 0 else col2
        s = ''
        if snow:
            s = ('<path fill="%s" d="M%s %sQ%s %s %s %sQ%s %s %s %sQ%s %s %s %sQ%s %s %s %sQ%s %s %s %sZ"/>' % (
                snow, f(ax), f(top - 0.6),
                f(ax + half * 0.16), f(top + th * 0.3), f(ax + half * 0.36), f(top + th * 0.5),
                f(ax + half * 0.22), f(top + th * 0.62), f(ax + half * 0.06), f(top + th * 0.47),
                f(ax - half * 0.08), f(top + th * 0.7), f(ax - half * 0.26), f(top + th * 0.56),
                f(ax - half * 0.4), f(top + th * 0.78), f(ax - half * 0.56), f(top + th * 0.72),
                f(ax - half * 0.2), f(top + th * 0.4), f(ax), f(top - 0.6)))
        out.append('<g%s><path fill="%s" d="%s"/>%s</g>' % (SH, c, p, s))
    return ''.join(out)


def swag(x0, y0, x1, y1, sag, n, k0=0, r=1.9, drop=2.4):
    """A string of lights: returns (wire path, bulb markup, glow markup)."""
    cx, cy = (x0 + x1) / 2.0, (y0 + y1) / 2.0 + sag * 2
    wire = 'M%s %sQ%s %s %s %s' % (f(x0), f(y0), f(cx), f(cy), f(x1), f(y1))
    bulbs, glows = [], []
    for k in range(1, n + 1):
        t = k / (n + 1.0)
        x = (1 - t) ** 2 * x0 + 2 * (1 - t) * t * cx + t * t * x1
        y = (1 - t) ** 2 * y0 + 2 * (1 - t) * t * cy + t * t * y1
        c = BULBS[(k0 + k) % 4]
        bulbs.append('<rect x="%s" y="%s" width="1.6" height="1.8" fill="#081520"/><ellipse cx="%s" cy="%s" rx="%s" ry="%s" fill="%s"/>'
                     % (f(x - 0.8), f(y - 0.2), f(x), f(y + drop), f(r * 0.86), f(r), c))
        glows.append('<circle cx="%s" cy="%s" r="%s" fill="%s"/>' % (f(x), f(y + drop), f(r * 2.6), c))
    return wire, ''.join(bulbs), ''.join(glows)


def lights(segments, r=1.9, sw=0.9):
    wires, bulbs, glows = [], [], []
    k0 = 0
    for (x0, y0, x1, y1, sag, n) in segments:
        w, b, g = swag(x0, y0, x1, y1, sag, n, k0, r)
        k0 += n
        wires.append(w); bulbs.append(b); glows.append(g)
    return ('<g filter="url(#a-blur3)" opacity=".6">%s</g><path d="%s" fill="none" stroke="#081520" stroke-width="%s"/>%s'
            % (''.join(glows), ''.join(wires), f(sw), ''.join(bulbs)))


def logo_paths(s=11.0, cap=62.0, xh=44.0, gap=7.5):
    """Geometric strip lettering for the word OcuRush. Returns (paths for 'Ocu', paths for 'Rush', total width). Baseline y=0."""
    h = s / 2.0
    L = []
    x = 0.0
    # O
    rx = (cap * 0.97 - s) / 2.0
    ry = (cap - s) / 2.0
    L.append('M%s %sa%s %s 0 1 0 %s 0a%s %s 0 1 0 %s 0z' % (f(x + h), f(-cap / 2), f(rx), f(ry), f(2 * rx), f(rx), f(ry), f(-2 * rx)))
    x += 2 * rx + s + gap
    # c
    r = (xh - s) / 2.0
    cx, cy, a = x + h + r, -xh / 2.0, math.radians(44)
    ex, ey = cx + r * math.cos(a), r * math.sin(a)
    L.append('M%s %sA%s %s 0 1 0 %s %s' % (f(ex), f(cy - ey), f(r), f(r), f(ex), f(cy + ey)))
    x = ex + h * 0.55 + gap

    def u(x):
        return 'M%s %sV%sA%s %s 0 0 0 %s %sV%s' % (f(x + h), f(-xh), f(-h - r), f(r), f(r), f(x + h + 2 * r), f(-h - r), f(-xh))
    L.append(u(x))
    x += 2 * r + s + gap + 1.5
    n_ocu = len(L)
    # R
    rb = (cap * 0.57 - h) / 2.0
    bw = 9.0
    top = -cap + h
    L.append('M%s 0V%sM%s %sH%sA%s %s 0 0 1 %s %sH%sM%s %sL%s 0' % (
        f(x + h), f(-cap), f(x + h), f(top), f(x + h + bw), f(rb), f(rb), f(x + h + bw), f(top + 2 * rb), f(x + h),
        f(x + h + bw * 0.55), f(top + 2 * rb), f(x + h + bw + rb + 1.5)))
    x += h + bw + rb + h + 3 + gap
    L.append(u(x))
    x += 2 * r + s + gap
    # s
    rs = (xh + s) / 4.0 - h
    scx = x + h + rs
    ty, by = -xh + h + rs, -h - rs
    a2 = math.radians(28)
    L.append('M%s %sA%s %s 0 1 0 %s %sA%s %s 0 1 1 %s %s' % (
        f(scx + rs * math.cos(a2)), f(ty - rs * math.sin(a2)), f(rs), f(rs), f(scx), f(-xh / 2.0),
        f(rs), f(rs), f(scx - rs * math.cos(a2)), f(by + rs * math.sin(a2))))
    x += 2 * rs + s + gap
    # h
    L.append('M%s 0V%sM%s %sA%s %s 0 0 1 %s %sV0' % (
        f(x + h), f(-cap), f(x + h), f(-xh + h + r), f(r), f(r), f(x + h + 2 * r), f(-xh + h + r)))
    x += 2 * r + s
    return L[:n_ocu], L[n_ocu:], x


# ---------- the scene ----------

def scene():
    o = []
    A = o.append
    A('<svg class="ill" viewBox="0 0 480 300" role="img" aria-labelledby="a-scene-t">')
    A('<title id="a-scene-t">Flat cut-paper scene. The loading dock before sunrise: bay 2 stands open and lit, '
      'a worker waits with a clipboard, and the snow in front of the bay is untouched.</title>')

    # sky
    A('<rect width="480" height="300" fill="#FDDC9A"/>')
    A('<circle cx="418" cy="194" r="24" fill="#FFF6DA" filter="url(#a-blur3)"/>')
    A(rings(418, 196, [(21, '#F9BE84'), (41, '#EE9C8F'), (65, '#BC84A2'), (93, '#7072AE'), (127, '#35598C'),
                       (167, '#1E436C'), (215, NAVY), (273, '#0C2236'), (337, '#081928')]))
    stars = [(18, 22, 1.2), (46, 50, .8), (150, 18, 1), (190, 40, .8), (232, 14, 1.2), (268, 36, .8), (310, 20, 1),
             (338, 50, .7), (372, 18, 1.0), (430, 30, .8), (462, 14, 1.1), (164, 50, .7), (296, 50, .6), (402, 52, .6),
             (452, 62, .6), (66, 12, .7), (212, 56, .6), (24, 54, .6)]
    A('<g fill="#FFF6DA">' + ''.join('<circle cx="%d" cy="%d" r="%s"/>' % (x, y, f(r)) for x, y, r in stars))
    A('<path d="%s%s%s"/></g>' % (sparkle(232, 14, 4), sparkle(18, 22, 3.4), sparkle(372, 18, 3.6)))
    A('<g%s><path fill="#FDF3D0" d="M112 18a14 14 0 1 0 11 22a11.4 11.4 0 0 1-11-22z"/></g>' % SH)

    # far hills with tiny pines, and the hill the road comes over
    A('<g%s><path fill="#9B86B9" d="M290 204C318 182 350 172 384 181C402 186 412 191 424 189C446 185 462 171 484 166V244H290Z"/>' % SH)
    tiny = [(331, 181, 9), (339, 179, 7), (350, 178, 11), (444, 185, 9), (454, 180, 8), (463, 176, 11), (472, 172, 8)]
    A('<path fill="#5A548F" d="' + ''.join('M%d %dl3.2 %dh-6.4z' % (x, y - h, h + 1) for x, y, h in tiny) + '"/></g>')
    A('<g%s><path fill="#6174AD" d="M312 216C338 200 372 197 398 205C404 207 408 208 412 208C430 205 456 197 484 191V250H312Z"/></g>' % SH)

    # road: packed snow in blue shade, first light at the far end
    A('<path fill="#B5C7E3" d="M380 206H484V304H380Z"/>')
    A('<path fill="#F7C9A4" opacity=".8" d="M410.5 208h4.5l6 22h-18z"/>')
    A('<path fill="none" stroke="#CDDAEF" stroke-width="1.7" stroke-linecap="round" d="M411.5 214C405 240 406 268 424 303M414.2 214C417 240 446 264 478 303"/>')
    # right bank, fence posts, pines
    A('<g%s><path fill="#E6EDF8" d="M415 207C440 206 462 203 484 202V259C452 250 410 238 415 207Z"/></g>' % SH)
    posts = [(421, 218, 5, 1.5), (427, 229, 8, 1.9), (441, 240, 11, 2.4), (459, 248, 14, 2.9), (478, 255, 17, 3.4)]
    A('<g%s>' % SH + ''.join('<rect x="%s" y="%s" width="%s" height="%s" fill="#0E2439"/><ellipse cx="%s" cy="%s" rx="%s" ry="%s" fill="#F7FAFE"/>'
                             % (f(x - w / 2), f(y - h), f(w), f(h), f(x), f(y - h), f(w * 0.85), f(w * 0.45)) for x, y, h, w in posts) + '</g>')
    A(pine(449, 244, 92, 50, 5, '#1C5257', '#236069'))
    A(pine(474, 256, 156, 86, 6, '#0F3A3D', '#14484A', lean=-0.6))
    # pine that peeks from behind the building
    A(pine(342, 224, 96, 52, 5, '#17474F', '#1D5560'))

    # yard: fresh snow
    A('<g%s><path fill="%s" d="M-4 222H326C350 220 382 217 410 207C401 226 395 246 394 268C393.5 280 394 292 397 304H-4Z"/></g>' % (SH, SNOW))
    A('<g fill="#D8E4F3"><path d="M14 264c30-8 62-6 88 2c-28-2-58 0-88 6z"/><path d="M296 250c24-6 52-5 74 1c-24-1-50 1-74 6z"/>'
      '<path d="M262 286c30-7 72-6 104 2c-34-2-70 0-104 6z"/><path d="M300 234c14-4 30-4 44 0c-14 0-30 1-44 4z"/></g>')
    # old tracks from bay 1
    A('<path fill="none" stroke="#D5E1F1" stroke-width="3.4" stroke-linecap="round" d="M18 226C16 250 9 276 -2 300M56 226C54 252 47 280 37 303"/>')
    # warm light from the open bay on untouched snow
    A('<path fill="#FFD890" opacity=".26" d="M116 222H220L296 304H34Z"/>')
    A('<path fill="#FFE9B8" opacity=".5" d="M130 222H206L252 304H78Z"/>')
    # lane guide lines, half buried
    A('<g stroke="#F2B632" stroke-width="3.2" stroke-linecap="round" fill="none"><path stroke-dasharray="13 9" d="M114 227L50 300"/>'
      '<path stroke-dasharray="13 9" stroke-dashoffset="7" d="M222 227L286 300"/></g>')
    A('<g fill="#F9FBFE"><ellipse cx="97" cy="247" rx="9" ry="3"/><ellipse cx="247" cy="259" rx="10" ry="3.2"/>'
      '<ellipse cx="68" cy="281" rx="11" ry="3.4"/><ellipse cx="270" cy="283" rx="9" ry="3"/></g>')

    # ---- building ----
    A('<g%s><rect x="-4" y="72" width="332" height="152" fill="%s"/></g>' % (SH, WALL))
    A('<path stroke="#17344F" stroke-width="1" d="' + ''.join('M%d 76V200' % x for x in range(8, 328, 12)) + '"/>')
    A('<clipPath id="a-wallclip"><rect x="-4" y="76" width="332" height="146"/></clipPath>')
    A('<g clip-path="url(#a-wallclip)"><ellipse cx="168" cy="162" rx="96" ry="76" fill="#FFB14E" opacity=".3" filter="url(#a-blur8)"/>'
      '<ellipse cx="258" cy="150" rx="40" ry="34" fill="#FFB14E" opacity=".22" filter="url(#a-blur8)"/></g>')
    # dock face
    A('<rect x="-4" y="200" width="332" height="22" fill="#3B5873"/><rect x="-4" y="200" width="332" height="2.2" fill="#5F7F9E"/>')
    A('<rect x="116" y="202" width="104" height="20" fill="#FFD27A" opacity=".3"/>')

    # bay 1, closed
    A('<g><rect x="-4" y="118" width="86" height="82" fill="#27507A"/>'
      '<path stroke="#1F4369" stroke-width="1.2" d="' + ''.join('M-4 %dH82' % y for y in range(126, 200, 8)) + '"/>'
      '<rect x="14" y="139" width="20" height="7" rx="1" fill="#0C2034"/><rect x="42" y="139" width="20" height="7" rx="1" fill="#0C2034"/>'
      '<rect x="14" y="139" width="20" height="2" rx="1" fill="#3D6C99"/><rect x="42" y="139" width="20" height="2" rx="1" fill="#3D6C99"/>'
      '<path fill="none" stroke="#0C2034" stroke-width="4" d="M-4 116H84V200"/>'
      '<rect x="0" y="197" width="82" height="3" fill="#6F879F"/>'
      '<rect x="4" y="205" width="9" height="13" rx="1.2" fill="#0A1826"/><rect x="68" y="205" width="9" height="13" rx="1.2" fill="#0A1826"/></g>')
    A('<g%s><rect x="22" y="93" width="40" height="15" rx="2.5" fill="#B9CCE0"/></g>' % SH)
    A('<text x="42" y="104.4" text-anchor="middle" font-family="%s" font-size="9.5" font-weight="800" letter-spacing=".6" fill="%s">BAY 1</text>' % (FONT, NAVY))

    # bay 2, open: the lit room
    A('<g><rect x="118" y="118" width="100" height="82" fill="#FFDF9E"/>'
      '<rect x="118" y="118" width="100" height="22" fill="#F5BD68"/><rect x="118" y="140" width="100" height="6" fill="#FBCE80"/>'
      '<rect x="118" y="192" width="100" height="8" fill="#EBA85A"/>')
    # rack and stock
    A('<path stroke="#B46A2C" stroke-width="2" d="M124 134V199M154 134V199M184 134V199M213 134V199"/>'
      '<path stroke="#B46A2C" stroke-width="2.4" d="M122 151H215M122 171H215M122 191H215"/>')
    boxes = [(127, 139, 12, 11, '#D6A265'), (141, 142, 9, 8, '#C4874A'), (157, 138, 11, 12, '#D9483B'), (170, 141, 10, 9, '#D6A265'),
             (187, 139, 10, 11, '#3E8E6A'), (200, 142, 10, 8, '#C4874A'),
             (127, 159, 10, 11, '#C4874A'), (139, 161, 12, 9, '#D6A265'), (157, 158, 9, 12, '#E9C78E'), (168, 161, 13, 9, '#C4874A'),
             (203, 160, 9, 10, '#D6A265'), (157, 179, 12, 11, '#D6A265'), (171, 181, 9, 9, '#C4874A'), (203, 178, 9, 12, '#D9483B')]
    A(''.join('<rect x="%d" y="%d" width="%d" height="%d" fill="%s"/>' % b for b in boxes))
    A('<path stroke="#FFD27A" stroke-width="1.6" d="M162.5 138v12M157 144h11M207.5 178v12M203 184h9"/><path stroke="#FBEFD2" stroke-width="1.6" d="M192 139v11M187 144.5h10"/>')
    # pallet of cartons with a finished basket on top
    A('<rect x="121" y="196" width="35" height="3.6" fill="#8A5A3B"/><rect x="122" y="181" width="16" height="15" fill="#C98F52"/>'
      '<rect x="139" y="181" width="16" height="15" fill="#BA7F45"/><rect x="130" y="167" width="17" height="14" fill="#D6A265"/>'
      '<path stroke="#EBCB98" stroke-width="1.6" d="M130 181v15M147 181v15M138.5 167v14"/>'
      '<path fill="none" stroke="#7A4A2A" stroke-width="1.4" d="M133.5 160a5 6 0 0 1 10 0"/>'
      '<circle cx="135.5" cy="159" r="2" fill="#D9483B"/><circle cx="139" cy="158" r="2.2" fill="#FBFDFF"/><circle cx="142" cy="159.2" r="1.9" fill="#3E8E6A"/>'
      '<path fill="#A9652E" d="M131.5 160h14l-1.6 7h-10.8z"/><path fill="#D9483B" d="M138.5 153.2l-3.2-2v4zM138.5 153.2l3.2-2v4z"/>')
    # the worker, looking down the road
    A('<g transform="translate(-5 0)">'
      '<path fill="#3A2416" d="M187 199.4v-4.4h7.4v4.4zM196.2 199.4v-4.4h7.2l1.6 4.4z"/>'
      '<path fill="#0E2439" d="M188 195.4v-16h6.2v16zM196.4 195.4v-16h6.2l.8 16z"/>'
      '<path fill="#D9483B" d="M185.6 182L187 163.4Q188 157 195.2 157Q202.4 157 203.4 163.4L205 182Z"/>'
      '<path fill="#FFD27A" d="M186 176h18.6l.2 2.6h-19z"/>'
      '<path fill="#B5382E" d="M198.6 161.5q5.4 2.6 5.6 9.5l-3.4 1.4q-.8-4.6-4.2-6.4z"/>'
      '<g transform="rotate(-9 204 170)"><rect x="199.6" y="164.4" width="9.6" height="12" rx="1" fill="#7A4A2A"/>'
      '<rect x="200.8" y="166" width="7.2" height="9.2" fill="#FFF8E7"/><rect x="202.6" y="163.4" width="3.6" height="2.2" rx=".6" fill="#5B6B7C"/>'
      '<path stroke="#9AA9B8" stroke-width=".7" d="M202 168.4h4.8M202 170.4h4.8M202 172.4h3.2"/></g>'
      '<circle cx="201.6" cy="172.2" r="1.7" fill="#C68A5E"/>'
      '<path fill="#FBEFD2" d="M189.4 157.6h11.8v3.6h-11.8zM190.4 160l-4.6 7.4 3 1.2 3.6-7.4z"/>'
      '<circle cx="195.6" cy="151" r="5.7" fill="#C68A5E"/>'
      '<path fill="%s" d="M189.5 150.4a6.1 6.1 0 0 1 12.2 0z"/><rect x="189" y="148.8" width="13.2" height="2.6" rx="1.3" fill="#F4F8FC"/>'
      '<circle cx="194.2" cy="143.2" r="2.1" fill="#F4F8FC"/>'
      '<g fill="#FFFFFF" opacity=".8"><ellipse cx="205.6" cy="152" rx="3" ry="1.9"/><ellipse cx="210.6" cy="149.6" rx="2.2" ry="1.5"/></g>'
      '</g>' % NAVY)
    # rolled-up door, frame, dock edge
    A('<rect x="118" y="118" width="100" height="10" fill="#2C5580"/><path stroke="#1F4369" stroke-width="1" d="M118 121.4H218M118 124.8H218"/>'
      '<rect x="118" y="127.4" width="100" height="2.6" fill="#0C2034"/><rect x="165" y="130" width="6" height="4" rx="1" fill="#0C2034"/>'
      '<path fill="none" stroke="#0C2034" stroke-width="4" d="M116 200V116H220V200"/></g>')
    A('<rect x="118" y="199" width="100" height="4.4" fill="url(#a-haz)"/><rect x="142" y="196.6" width="52" height="3" fill="#8497AB"/>'
      '<rect x="120" y="205" width="9" height="13" rx="1.2" fill="#0A1826"/><rect x="207" y="205" width="9" height="13" rx="1.2" fill="#0A1826"/>')
    # bay sign and lamp
    A('<path fill="#FFE7A8" opacity=".3" d="M160 86h16l14 24h-44z"/>')
    A('<g%s><rect x="145" y="93" width="46" height="15.5" rx="2.5" fill="#F7FAFE"/><path fill="#0C2034" d="M159 82h18l3 5.2h-24z"/>'
      '<rect x="166.6" y="76" width="2.8" height="6.4" fill="#0C2034"/></g>' % SH)
    A('<rect x="162" y="87" width="12" height="1.8" rx=".9" fill="#FFE7A0"/>')
    A('<text x="168" y="104.6" text-anchor="middle" font-family="%s" font-size="10" font-weight="800" letter-spacing=".6" fill="%s">BAY 2</text>' % (FONT, NAVY))
    # wall clock: ten past six
    A('<g%s><circle cx="214" cy="100.6" r="8.6" fill="#0C2034"/></g>' % SH)
    A('<circle cx="214" cy="100.6" r="6.6" fill="#F7FAFE"/><path stroke="%s" stroke-width="1.5" stroke-linecap="round" fill="none" d="M214 100.6l-.4 3.800M214 100.6l4.300-2.500"/>'
      '<circle cx="214" cy="100.6" r="1" fill="#D9483B"/>' % NAVY)
    # dock signal
    A('<rect x="225" y="143" width="8.4" height="17" rx="2" fill="#0A1826"/><circle cx="229.2" cy="148" r="4.6" fill="#58E09A" opacity=".45" filter="url(#a-blur3)"/>'
      '<circle cx="229.2" cy="148" r="2.5" fill="#58E09A"/><circle cx="229.2" cy="155" r="2.5" fill="#5A2320"/>')

    # office end: sign, window, red door, steps
    A('<g%s><rect x="240" y="93" width="80" height="15.5" rx="2" fill="#0C2034"/></g>' % SH)
    A('<text x="280" y="104.2" text-anchor="middle" font-family="%s" font-size="8.6" font-weight="700" letter-spacing="1.7" fill="#F4F8FC">RECEIVING</text>' % FONT)
    A('<rect x="239" y="128" width="40" height="38" fill="#0C2034"/><rect x="242" y="131" width="34" height="32" fill="#FFD98C"/>'
      '<path fill="#2E7D5B" d="M252 141l6 12h-3.4l4 8h-13.2l4-8h-3.4z"/><rect x="250.6" y="160" width="2.8" height="3" fill="#7A4A2A"/>'
      '<g fill="#E9573F"><circle cx="250.4" cy="151" r="1"/><circle cx="254.4" cy="157" r="1"/></g><g fill="#FFF6DA"><circle cx="253.6" cy="147.6" r=".9"/><circle cx="249.6" cy="157.6" r=".9"/></g>'
      '<path fill="#F2B95C" d="M263 163v-9a4 4 0 0 1 8 0v9z"/>'
      '<path stroke="#0C2034" stroke-width="2" d="M259 131v32M242 147h34"/>'
      '<path fill="#F7FAFE" d="M237 166.5q4-4 10-3q6-2.6 12-.6q8-2.2 14 .2q5-.6 8 3.4q0 2.5-3 2.5h-38q-3 0-3-2.5z"/>')
    A('<g%s><rect x="288" y="150" width="28" height="50" fill="#0C2034"/></g>' % SH)
    A('<rect x="291" y="153" width="22" height="47" fill="#C8463A"/><rect x="295.5" y="157" width="13" height="12" fill="#FFD98C"/>'
      '<path stroke="#0C2034" stroke-width="1.4" d="M302 157v12"/>'
      '<circle cx="302" cy="182" r="5.6" fill="none" stroke="#2E7D5B" stroke-width="3.4"/>'
      '<g fill="#58C08A"><circle cx="297.4" cy="179.4" r="1"/><circle cx="306" cy="185.4" r="1"/><circle cx="299.4" cy="186.8" r="1"/><circle cx="305.6" cy="178" r="1"/></g>'
      '<path fill="#FBEFD2" d="M302 187.2l-3.4 3v-5.2zM302 187.2l3.4 3v-5.2z"/><circle cx="302" cy="187.2" r="1.1" fill="#F2B632"/>'
      '<circle cx="310.2" cy="176" r="1.2" fill="#F2B632"/>')
    A('<path fill="#0C2034" d="M297 141h10l2 4h-14z"/><rect x="298.6" y="145" width="6.8" height="1.6" rx=".8" fill="#FFE7A0"/>')
    A('<g%s><rect x="284" y="200" width="36" height="3.4" fill="#8497AB"/><rect x="286" y="203.4" width="32" height="6.2" fill="#4A6582"/>'
      '<rect x="283" y="209.6" width="38" height="6.2" fill="#56738F"/><rect x="280" y="215.8" width="44" height="7" fill="#4A6582"/></g>' % SH)
    A('<g fill="#F7FAFE"><rect x="283" y="208.4" width="38" height="2.2" rx="1.1"/><rect x="280" y="214.6" width="44" height="2.2" rx="1.1"/></g>')
    A('<path fill="none" stroke="#0C2034" stroke-width="1.7" stroke-linecap="round" d="M321.4 222V188M321.4 189.5H316"/>')

    # roof: fascia, snow, icicles, vent with steam
    A('<g fill="#C9D6EC" opacity=".5"><circle cx="286" cy="34" r="6"/><circle cx="295" cy="24" r="7.5"/><circle cx="307" cy="14" r="6"/></g>')
    A('<rect x="274" y="42" width="15" height="18" fill="#17344F"/><rect x="271" y="39.6" width="21" height="4" rx="1" fill="#0C2034"/>'
      '<ellipse cx="281.5" cy="39.6" rx="9" ry="2.8" fill="#F7FAFE"/>')
    A('<rect x="-4" y="66" width="333" height="10" fill="%s"/>' % DEEP)
    A('<path fill="#CFE0F2" d="M28 76l1.8 7 1.8-7zM33 76l1.2 4.4 1.2-4.4zM98 76l2 8.4 2-8.4zM104 76l1.3 5 1.3-5zM232 76l1.6 6 1.6-6zM238 76l2.2 10 2.2-10zM244.4 76l1.3 5.4 1.3-5.4zM306 76l1.8 7 1.8-7zM196 76l1.3 4.6 1.3-4.6z"/>')
    A('<g%s><path fill="#F7FAFE" d="M-4 70V58C18 53.6 44 57 70 55C110 52 150 57 190 55C230 53 270 57.4 300 55C316 53.8 327 55.6 334 60'
      'C338.4 63.4 336 71 330 70.6C329 74.4 322.6 74.6 321 70.4H262C260 76.2 253 76 251.4 70.4H182C180 77.4 172 77.2 170.6 70.4H92C90 75.4 84.4 75.4 82.6 70.4Z"/></g>' % SH)
    A('<path fill="#D8E4F3" d="M20 60c20-3 44-2 60-1c-20 0-40 1-60 4zM150 59c24-3 50-2 70-1c-24 0-46 1-70 4z"/>')
    # drainpipe
    A('<rect x="322.4" y="76" width="3.6" height="146" fill="#122C45"/><rect x="321.2" y="118" width="6" height="2" fill="#0C2034"/><rect x="321.2" y="168" width="6" height="2" fill="#0C2034"/>')

    # lamp post with its pool of light
    A('<ellipse cx="372" cy="237" rx="36" ry="8.4" fill="#FFE2A6" opacity=".7"/>')
    A('<circle cx="372" cy="107" r="30" fill="#FFC56B" opacity=".45" filter="url(#a-blur8)"/>')
    A('<g%s><rect x="370.4" y="114" width="3.2" height="121" fill="#0A1826"/><rect x="366.6" y="232" width="10.8" height="5" rx="1" fill="#0A1826"/>'
      '<path fill="#0A1826" d="M363.4 99h17.2l-2.4 16h-12.4z"/><rect x="361" y="96" width="22" height="3.6" rx="1" fill="#0A1826"/></g>' % SH)
    A('<path fill="#FFE7A0" d="M365.6 101h12.8l-1.8 12h-9.2z"/><path stroke="#0A1826" stroke-width="1" d="M372 101v12"/>'
      '<ellipse cx="372" cy="96" rx="10" ry="2.8" fill="#F7FAFE"/>')
    # string lights: along the eave, then out to the lamp post and off to the pines
    segs = [(x, 79, x + 41, 79, 3.6, 4) for x in range(0, 328, 41)]
    segs += [(328, 79, 371, 112, 5, 4), (373, 112, 484, 92, 12, 9)]
    A(lights(segs))

    # arrow sign at the road
    A('<g%s><rect x="386.8" y="231" width="2.4" height="17" fill="#0E2439"/><path fill="#F7FAFE" d="M399 220h-17l-6 5.6 6 5.6h17z"/></g>' % SH)
    A('<path fill="%s" d="M395 224.2h-9v-2l-4 3.4 4 3.4v-2h9z"/><ellipse cx="390.5" cy="220" rx="8" ry="1.9" fill="#F7FAFE"/>' % NAVY)

    # a red bird keeps watch on the sign
    A('<g%s><path fill="#B5382E" d="M383.600 215.400l-5.600-2.400 1.400 4.600z"/><ellipse cx="387.400" cy="215.600" rx="4.600" ry="3.300" fill="%s"/>'
      '<circle cx="390.800" cy="212.600" r="2.500" fill="%s"/><path fill="%s" d="M387.800 211.200l1.800-3.400 1.600 2.600z"/></g>'
      '<path fill="%s" d="M393 212.200l2.800.700-2.800 1z"/><circle cx="391.400" cy="212.200" r=".6" fill="#0C2034"/>' % (SH, RED, RED, RED, GOLD))
    # far-off lights on the hills
    A('<g fill="#FFE7A0"><circle cx="356" cy="182" r=".9"/><circle cx="360.500" cy="183.400" r=".8"/><circle cx="437" cy="190" r=".9"/></g>')
    # cone and wheel chocks, waiting
    A('<g%s><rect x="243.6" y="247" width="18.8" height="3" rx="1" fill="#0E2439"/><path fill="#F08A3C" d="M248.6 247l3.2-15.4h2.4l3.2 15.4z"/>'
      '<path fill="#F2B632" d="M86 240h13l-13-7.4zM103 245h13l-13-7.4z"/></g>' % SH)
    A('<path fill="#FBFDFF" d="M250.3 239h5.4l.7 3.4h-6.8z"/><ellipse cx="253" cy="231.8" rx="2.6" ry="1.5" fill="#FBFDFF"/>')

    # foreground drifts
    A('<g filter="url(#a-sh-b)"><path fill="#FFFFFF" d="M-4 270C24 262 62 266 92 281C104 287 114 295 120 304H-4Z"/>'
      '<path fill="#FFFFFF" d="M300 304C312 292 336 284 360 286C374 287.4 388 293 398 304Z"/></g>')
    A('<path fill="#D8E4F3" d="M4 284c22-8 52-6 76 6c-26-6-50-6-76 2z"/>')
    A('</svg>')
    return ''.join(o)


# ---------- the title card ----------

def title():
    o = []
    A = o.append
    A('<svg class="ill" viewBox="0 0 480 300" role="img" aria-labelledby="a-title-t">')
    A('<title id="a-title-t">Flat cut-paper title card. OcuRush: Play the week before you work it.</title>')
    A('<rect width="480" height="300" fill="#FDDC9A"/>')
    A('<circle cx="240" cy="258" r="22" fill="#FFF6DA" filter="url(#a-blur3)"/>')
    A(rings(240, 262, [(17, '#F9BE84'), (29, '#EE9C8F'), (41, '#BC84A2'), (52, '#7072AE'), (63, '#35598C'),
                       (124, '#1E436C'), (186, NAVY), (256, '#0C2236'), (326, '#081928')]))
    stars = [(30, 60, 1.1), (64, 112, .8), (26, 150, .7), (104, 52, .9), (142, 86, .6), (360, 48, .9), (402, 96, .7), (446, 62, 1.1),
             (458, 138, .7), (330, 92, .6), (86, 174, .6), (410, 170, .6), (200, 52, .6), (280, 56, .7)]
    A('<g fill="#FFF6DA">' + ''.join('<circle cx="%d" cy="%d" r="%s"/>' % (x, y, f(r)) for x, y, r in stars))
    A('<path d="%s%s%s"/></g>' % (sparkle(64, 112, 3.4), sparkle(446, 62, 4), sparkle(360, 48, 3)))

    # hills
    A('<g%s><path fill="#6174AD" d="M-4 236C40 220 96 222 150 238C186 248 214 252 240 252C270 252 300 246 336 236C388 222 440 222 484 232V304H-4Z"/></g>' % SH)
    tiny = [(318, 240, 9), (327, 237, 12), (337, 235, 8), (160, 240, 9), (170, 243, 7)]
    A('<path fill="#3F4C86" d="' + ''.join('M%d %dl3.4 %dh-6.8z' % (x, y - h, h + 1) for x, y, h in tiny) + '"/>')
    # warehouse on the left hill
    A('<ellipse cx="88" cy="238" rx="56" ry="26" fill="#FFB14E" opacity=".28" filter="url(#a-blur8)"/>')
    A('<g%s><rect x="46" y="212" width="86" height="34" fill="%s"/><rect x="44" y="208" width="90" height="5" fill="%s"/>'
      '<rect x="112" y="198" width="9" height="11" fill="#17344F"/></g>' % (SH, WALL, DEEP))
    A('<g fill="#FFD98C"><rect x="54" y="224" width="17" height="22"/><rect x="80" y="224" width="17" height="22"/><rect x="106" y="224" width="17" height="22"/></g>')
    A('<path stroke="#27507A" stroke-width="1" d="M80 228h17M80 232h17M80 236h17M80 240h17M80 244h17"/><rect x="80" y="224" width="17" height="22" fill="#27507A" opacity=".85"/>')
    A('<path fill="#F7FAFE" d="M42 209.6v-4c20-3 52-3 72-2.4c8 .2 16 .6 22 2.2v4.2z"/><ellipse cx="116.5" cy="198" rx="6" ry="2" fill="#F7FAFE"/>')
    A('<g fill="#C9D6EC" opacity=".5"><circle cx="120" cy="190" r="4"/><circle cx="126" cy="182" r="5"/><circle cx="134" cy="174" r="4"/></g>')
    A(lights([(46, 214, 89, 214, 2.4, 5), (89, 214, 132, 214, 2.4, 5)], r=1.3, sw=.6))

    # road and truck
    A('<g%s><path fill="#C9D6EC" d="M-4 262C60 244 130 246 200 256C260 264 330 262 400 250C430 245 458 244 484 246V304H-4Z"/></g>' % SH)
    A('<path fill="#FFE9B0" opacity=".38" d="M282 250L240 243V259Z"/>')
    A('<g%s><rect x="295" y="231" width="37" height="20" rx="1.6" fill="#FDEFD0"/><path fill="%s" d="M295 251v-11.6h-8.6l-6.4 6.2v5.4z"/></g>' % (SH, RED))
    A('<rect x="295" y="243" width="37" height="3" fill="%s"/><path fill="#FFE7A8" d="M287.4 241.4h5.6v4.8h-10.4z"/>'
      '<rect x="294" y="229" width="39" height="3.4" rx="1.7" fill="#FFFFFF"/><rect x="279" y="247.6" width="2.4" height="2.4" fill="#FFF6DA"/>'
      '<g fill="#0A1826"><circle cx="289" cy="252" r="3.7"/><circle cx="323" cy="252" r="3.7"/></g><g fill="#9FB6D3"><circle cx="289" cy="252" r="1.3"/><circle cx="323" cy="252" r="1.3"/></g>' % GOLD)

    # pines
    A(pine(398, 262, 70, 40, 5, '#1C5257', '#236069'))
    A(pine(436, 274, 112, 62, 5, '#0F3A3D', '#14484A'))
    A(pine(18, 276, 104, 60, 5, '#0F3A3D', '#14484A'))
    A(pine(466, 282, 64, 38, 4, '#17474F', '#1D5560'))
    # front snow
    A('<g filter="url(#a-sh-b)"><path fill="#F7FAFE" d="M-4 280C50 264 120 268 190 278C250 286 330 286 400 276C430 272 460 272 484 276V304H-4Z"/></g>')
    A('<path fill="#D8E4F3" d="M60 286c40-8 90-6 130 2c-44-4-86-2-130 4zM300 290c30-6 70-6 100 0c-34-2-66-1-100 4z"/>')
    # a wrapped parcel in the snow
    A('<g%s><rect x="214" y="268" width="24" height="18" rx="1.5" fill="%s"/><rect x="212" y="264" width="28" height="6" rx="1.5" fill="#E9573F"/></g>' % (SH, RED))
    A('<rect x="223.4" y="264" width="5.2" height="22" fill="%s"/><path fill="%s" d="M226 264c-6-8-13-5-9-1c2 2 6 2 9 1zM226 264c6-8 13-5 9-1c-2 2-6 2-9 1z"/>' % (WARM, WARM))
    A('<ellipse cx="226" cy="287" rx="17" ry="2.6" fill="#D8E4F3"/>')

    # string lights across the top
    A(lights([(-6, 18, 120, 22, 13, 9), (120, 22, 240, 14, 13, 9), (240, 14, 360, 22, 13, 9), (360, 22, 486, 16, 13, 9)], r=2.5, sw=1))

    # the name, in strips of paper
    ocu, rush, w = logo_paths()
    sc = 0.96
    tx = 240 - w * sc / 2
    A('<g transform="translate(%s 150) scale(%s)" fill="none" stroke-linejoin="round">' % (f(tx), f(sc)))
    A('<g filter="url(#a-sh-b)" stroke="#081A2B" stroke-width="18.5" stroke-linecap="round"><path d="%s"/></g>' % ''.join(ocu + rush))
    A('<g%s stroke-width="11"><path stroke="#FFFFFF" d="%s"/><path stroke="%s" d="%s"/></g>' % (SH, ''.join(ocu), WARM, ''.join(rush)))
    A('</g>')
    A('<text x="240" y="187" text-anchor="middle" font-family="%s" font-size="17" font-weight="600" letter-spacing=".4" fill="#F7FAFE">Play the week before you work it.</text>' % FONT)
    A('</svg>')
    return ''.join(o)


# ---------- six item pictures ----------

def _item(idn, label, body):
    return ('<svg class="ill" viewBox="0 0 96 96" role="img" aria-label="%s"><circle cx="48" cy="48" r="41" fill="#1D4165"/>'
            '<circle cx="48" cy="48" r="41" fill="none" stroke="#2B5682" stroke-width="1.5"/>%s</svg>' % (label, body))


def items():
    out = []
    # candy cane
    out.append(('Candy cane', _item('cane', 'Candy cane, flat cut-paper style',
        '<g transform="rotate(14 48 48)"><g%s><path d="M42 80V38a13 13 0 0 1 26 0v6" fill="none" stroke="url(#a-cane)" stroke-width="12.5" stroke-linecap="round"/></g>'
        '<path d="M37.6 78V40" fill="none" stroke="#FFFFFF" stroke-width="1.6" stroke-linecap="round" opacity=".7"/>'
        '<g%s><path fill="#2E7D5B" d="M42 58c-10-9-18-4-14 3c3 5 9 2 14-3zM42 58c10-9 18-4 14 3c-3 5-9 2-14-3z"/>'
        '<path fill="#2E7D5B" d="M40 58l-7 13 6-2 3 5 2-15zM44 58l7 13-6-2-3 5z"/><circle cx="42" cy="58" r="3.6" fill="#58C08A"/></g></g>' % (SH, SH))))
    # gingerbread cookie
    out.append(('Gingerbread cookie', _item('ginger', 'Gingerbread cookie, flat cut-paper style',
        '<g%s fill="#B5713A" stroke="#B5713A" stroke-linecap="round"><circle cx="48" cy="28" r="13" stroke="none"/>'
        '<rect x="37" y="38" width="22" height="28" rx="9" stroke="none"/>'
        '<path fill="none" stroke-width="12" d="M44 47L26 42M52 47L70 42M43 62L36 78M53 62L60 78"/></g>'
        '<path fill="#C98850" d="M38 22a13 13 0 0 1 20 0a16 16 0 0 0-20 0z"/>'
        '<g fill="none" stroke="#FFF8E7" stroke-width="2.4" stroke-linecap="round" stroke-linejoin="round">'
        '<path d="M42 31.5q6 5.5 12 0"/><path d="M24.6 37.6l2.6 3.6 1-4.6 2.8 3.8"/><path d="M71.4 37.6l-2.6 3.6-1-4.6-2.8 3.8"/>'
        '<path d="M31.2 72.6l3.8-1.6-.6 4.4 4-1.6"/><path d="M64.8 72.6l-3.8-1.6.6 4.4-4-1.6"/></g>'
        '<circle cx="43" cy="25.6" r="1.9" fill="#4A2A1C"/><circle cx="53" cy="25.6" r="1.9" fill="#4A2A1C"/>'
        '<circle cx="48" cy="47" r="2.9" fill="#D9483B"/><circle cx="48" cy="57" r="2.9" fill="#58C08A"/>' % SH)))
    # chocolate figure
    out.append(('Chocolate Santa', _item('choc', 'Molded dark chocolate Santa figure, flat cut-paper style',
        '<ellipse cx="48" cy="82" rx="21" ry="3.6" fill="#0E2439" opacity=".6"/>'
        '<g%s><path fill="#6B3C25" d="M29 81C24 62 31 47 48 45C65 47 72 62 67 81Z"/></g>'
        '<path fill="#82502F" d="M30.6 62c-1 8 0 13 1.6 17h5c-4-6-4-13-2-21zM65.4 62c1 8 0 13-1.6 17h-5c4-6 4-13 2-21z"/>'
        '<rect x="29" y="64" width="38" height="5.6" fill="#3A2015"/><rect x="43.4" y="62.6" width="9.2" height="8.4" rx="1.4" fill="none" stroke="#9C6A44" stroke-width="1.8"/>'
        '<circle cx="48" cy="57" r="1.9" fill="#3A2015"/><circle cx="48" cy="75" r="1.9" fill="#3A2015"/>'
        '<g%s><path fill="#A06E48" d="M36.4 38C35 56 44 60 48 60C52 60 61 56 59.6 38Z"/></g>'
        '<path fill="#82502F" d="M40 38h16v5.4q-8 3-16 0z"/><circle cx="44.2" cy="40.6" r="1.3" fill="#3A2015"/><circle cx="51.8" cy="40.6" r="1.3" fill="#3A2015"/>'
        '<path fill="#B88558" d="M48 44.6c-3-2.2-7-1-7.6 1.6c3 1.6 5.6 1 7.6-.4c2 1.4 4.6 2 7.6.4c-.6-2.6-4.600-3.8-7.6-1.600z"/>'
        '<g%s><path fill="#6B3C25" d="M36.600 34C39 19 51 11 63 15.600C57.600 18 59 27 60.400 34Z"/></g>'
        '<g%s><rect x="33.6" y="31.4" width="28.8" height="7.6" rx="3.8" fill="#A06E48"/><circle cx="64" cy="15" r="5.2" fill="#A06E48"/></g>'
        '<path fill="none" stroke="#C99A6E" stroke-width="1.8" stroke-linecap="round" d="M41.6 27c1.600-5.600 5-9 9.600-10.400M34 70c-.6-5 .2-9 2-12.600"/>' % (SH, SH, SH, SH))))
    # gift basket
    out.append(('Gift basket', _item('basket', 'Gift basket, flat cut-paper style',
        '<path fill="none" stroke="#8A5A3B" stroke-width="5" d="M26 54C26 16 70 16 70 54"/>'
        '<g%s><path d="M33 54V33a7 7 0 0 1 14 0v3" fill="none" stroke="url(#a-cane)" stroke-width="6.4" stroke-linecap="round"/></g>'
        '<g%s><rect x="50" y="34" width="20" height="22" rx="1.5" fill="#2E7D5B"/></g><rect x="58" y="34" width="4.4" height="22" fill="#FFD27A"/><rect x="50" y="41" width="20" height="4" fill="#FFD27A"/>'
        '<g%s><circle cx="45" cy="45" r="9.6" fill="#B5713A"/></g><path fill="none" stroke="#FFF8E7" stroke-width="1.8" stroke-linecap="round" d="M39.4 44q5.600 5 11.2 0"/>'
        '<circle cx="42" cy="41" r="1.2" fill="#4A2A1C"/><circle cx="48" cy="41" r="1.2" fill="#4A2A1C"/>'
        '<path fill="#1F6A4C" d="M62 54c2-10 8-14 14-13c-3 2-5 5-5.600 8c3-2 6-2 8 0c-4 0-8 2-10 5z"/>'
        '<g%s><path fill="url(#a-weave)" d="M22 53H74L68.400 83H27.600Z"/></g>'
        '<path fill="#8A5A3B" opacity=".35" d="M61 53h13l-5.600 30h-9z"/>'
        '<g%s><rect x="19" y="49" width="58" height="8" rx="4" fill="#A9652E"/></g>'
        '<g%s><path fill="#D9483B" d="M48 21c-8-9-17-6-14 1c2 5 9 3 14-1zM48 21c8-9 17-6 14 1c-2 5-9 3-14-1z"/><path fill="#B5382E" d="M46.400 21l-5 11 5-1.600 1.600 4zM49.600 21l5 11-5-1.600-1.600 4z"/>'
        '<circle cx="48" cy="21" r="3.4" fill="#E9573F"/></g>' % (SH, SH, SH, SH, SH, SH))))
    # pallet of boxes
    bx = []
    for (x, y, w, h, c) in [(15, 54, 22, 20, '#D6A265'), (37, 54, 22, 20, '#C98F52'), (59, 54, 22, 20, '#D6A265'),
                            (15, 34, 22, 20, '#C98F52'), (37, 34, 22, 20, '#D6A265'), (59, 34, 22, 20, '#BA7F45'),
                            (26, 15, 22, 19, '#D6A265'), (48, 15, 22, 19, '#C98F52')]:
        bx.append('<rect x="%d" y="%d" width="%d" height="%d" fill="%s"/><rect x="%s" y="%d" width="4.4" height="%d" fill="#EDD0A0"/>' % (x, y, w, h, c, f(x + w / 2 - 2.2), y, h))
    out.append(('Pallet of boxes', _item('pallet', 'Pallet of boxes, flat cut-paper style',
        '<g transform="translate(48 50) scale(.86) translate(-48 -50)"><g%s>' % SH + ''.join(bx) + '</g>'
        '<path stroke="#8A5A3B" stroke-width="1.1" opacity=".55" d="M15 54h66M15 34h66M37 34v40M59 34v40M48 15v19"/>'
        '<path fill="%s" d="M20.400 61.600l3-4 3 4h-2v5h-2v-5zM64.400 22.600l3-4 3 4h-2v5h-2v-5z"/>'
        '<rect x="12" y="43" width="72" height="3.4" fill="%s"/>'
        '<g%s><rect x="11" y="74" width="74" height="4.400" fill="#A9652E"/><rect x="11" y="84" width="74" height="3.400" fill="#A9652E"/>'
        '<path fill="#7A4A2A" d="M13 78.400h11v5.600h-11zM42.500 78.400h11v5.600h-11zM72 78.400h11v5.600h-11z"/></g></g>' % (NAVY, RED, SH))))
    # damp air warning
    out.append(('Damp air warning', _item('damp', 'Damp air warning sign, flat cut-paper style',
        '<g fill="none" stroke="#8DB8E2" stroke-width="3.400" stroke-linecap="round"><path d="M7 30q6-6 12 0t12 0"/><path d="M65 30q6-6 12 0t12 0"/>'
        '<path d="M5 46q5-5 10 0"/><path d="M81 46q5-5 10 0"/></g>'
        '<g%s><path fill="%s" stroke="%s" stroke-width="9" stroke-linejoin="round" d="M48 20L79 74H17Z"/></g>'
        '<path fill="none" stroke="#14202B" stroke-width="2.600" stroke-linejoin="round" d="M48 20L79 74H17Z"/>'
        '<path fill="#14202B" d="M48 33C55 43 58.400 49 58.400 54.400A10.400 10.400 0 0 1 37.600 54.400C37.600 49 41 43 48 33Z"/>'
        '<path fill="none" stroke="#8DB8E2" stroke-width="2.200" stroke-linecap="round" d="M42 54.600a6 6 0 0 0 4 5.400"/>'
        '<path fill="none" stroke="#14202B" stroke-width="2.400" stroke-linecap="round" d="M33 70q3.800-3.600 7.600 0t7.600 0t7.600 0t7.600 0"/>' % (SH, GOLD, GOLD))))
    return out
