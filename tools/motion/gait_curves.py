"""Convert ref_pose.py output into gait curves for BullRig (data/gait_curves/*.json).
Run with the motion venv: python tools/motion/gait_curves.py POSE_DIR OUT.json first last [gait]
Method: estimate the stride period, fold every frame of [first,last] onto one stride, fit 3 harmonics per
signal (a seamless loop by construction), then sample. Touchdown = hoof most forward of its girdle,
lift-off = hoof most rearward (camera-independent; the footage pans). Phase 0 = LH touchdown."""
import sys, json, math
import numpy as np

H = 3
LEGS = {"LF": (5, 6, 7), "RF": (8, 9, 10), "LH": (11, 12, 13), "RH": (14, 15, 16)}

def fit(t, y, T):
    cols = [np.ones_like(t)]
    for k in range(1, H + 1):
        cols += [np.cos(2 * np.pi * k * t / T), np.sin(2 * np.pi * k * t / T)]
    A = np.stack(cols, 1)
    ok = np.isfinite(y)
    c, res, *_ = np.linalg.lstsq(A[ok], y[ok], rcond=None)
    return c, float(np.mean((A[ok] @ c - y[ok]) ** 2))

def ev(c, ph):  # ph in cycles
    v = c[0]
    for k in range(1, H + 1):
        v += c[2 * k - 1] * np.cos(2 * np.pi * k * ph) + c[2 * k] * np.sin(2 * np.pi * k * ph)
    return v

def ang(a, b, c):
    v1, v2 = a - b, c - b
    return np.degrees(np.arccos(np.clip((v1 * v2).sum(-1) / (np.linalg.norm(v1, axis=-1) * np.linalg.norm(v2, axis=-1) + 1e-9), -1, 1)))

def main():
    d, out, f0, f1 = sys.argv[1], sys.argv[2], int(sys.argv[3]), int(sys.argv[4])
    gait = sys.argv[5] if len(sys.argv) > 5 else "gallop"
    kp = json.load(open(d + "/keypoints.json"))
    fps = kp["fps"]
    p = np.array([[v if v is not None else [np.nan, np.nan] for v in f] for f in kp["smooth"]], float)[f0:f1 + 1]
    t = np.arange(len(p), dtype=float)
    body = np.linalg.norm(p[:, 3] - p[:, 4], axis=1)
    dirn = 1.0 if p[-1, 3, 0] > p[-1, 4, 0] else -1.0
    sig = {}
    for n, (a, b, c) in LEGS.items():
        sig[n + "_reach"] = dirn * (p[:, c, 0] - p[:, a, 0]) / body
        sig[n + "_ext"] = (p[:, c, 1] - p[:, a, 1]) / body
        sig[n + "_angle"] = ang(p[:, a], p[:, b], p[:, c])
    trunk = np.degrees(np.arctan2(-(p[:, 3, 1] - p[:, 4, 1]), np.abs(p[:, 3, 0] - p[:, 4, 0])))
    sig["trunk_pitch"] = trunk
    def bob(y):
        k = np.ones(15) / 15.0
        yy = np.where(np.isfinite(y), y, np.nanmean(y))
        slow = np.convolve(np.pad(yy, 7, mode="edge"), k, mode="valid")
        return -(y - slow) / body
    sig["shoulder_bob"] = bob((p[:, 5, 1] + p[:, 8, 1]) / 2)
    sig["hip_bob"] = bob((p[:, 11, 1] + p[:, 14, 1]) / 2)
    sig["head_bob"] = bob(p[:, 2, 1])
    sig["neck"] = np.degrees(np.arctan2(-(p[:, 2, 1] - p[:, 3, 1]), dirn * (p[:, 2, 0] - p[:, 3, 0]))) - trunk
    # Period: the value that best explains all limb signals with 3 harmonics.
    keys = [k for k in sig if k.endswith("_angle") or k.endswith("_reach")]
    best = min(np.arange(float(sys.argv[6]) if len(sys.argv)>6 else 11.0, float(sys.argv[7]) if len(sys.argv)>7 else 20.0, 0.05), key=lambda T: sum(fit(t, (sig[k] - np.nanmean(sig[k])) / (np.nanstd(sig[k]) + 1e-9), T)[1] for k in keys))
    T = float(best)
    coef = {k: fit(t, v, T)[0] for k, v in sig.items()}
    ph = np.linspace(0, 1, 721)[:-1]
    td = {n: float(ph[np.argmax(ev(coef[n + "_reach"], ph * T / T * 1.0 if False else ph))]) for n in LEGS}
    # ev works in cycles; the fit used frames, so convert: phase in cycles = frame / T.
    def curve(k): return lambda q: ev(coef[k], q)
    td = {n: float(ph[np.argmax(curve(n + "_reach")(ph))]) for n in LEGS}
    lo = {n: float(ph[np.argmin(curve(n + "_reach")(ph))]) for n in LEGS}
    zero = td["LH"]
    res = {"source": d, "frames": [f0, f1], "fps": fps, "gait": gait, "period_frames": round(T, 2),
           "period_s": round(T / fps, 4), "note": "phase 0 = LH touchdown; swing profiles sampled at 9 points from lift-off (0) to touchdown (1)",
           "legs": {}, "samples": 16}
    for n in LEGS:
        off = (td[n] - zero) % 1.0
        lift_off = (lo[n] - zero) % 1.0
        duty = (lift_off - off) % 1.0
        s = np.linspace(0, 1, 9)
        sw = (lo[n] + s * ((td[n] - lo[n]) % 1.0)) % 1.0
        reach = curve(n + "_reach")(sw)
        ext = curve(n + "_ext")(sw)
        angle = curve(n + "_angle")(sw)
        full = curve(n + "_ext")(ph).max()
        res["legs"][n] = {
            "offset": round(off, 3), "duty": round(duty, 3),
            "swing_forward": np.round((reach - reach[0]) / (reach[-1] - reach[0] + 1e-9), 3).tolist(),
            "swing_lift": np.round(np.clip((full - ext) / (full - ext).max(), 0, 1), 3).tolist(),
            "swing_fold": np.round(np.clip((angle.max() - angle) / (angle.max() - angle.min() + 1e-9), 0, 1), 3).tolist(),
            "stride_body_lengths": round(float(curve(n + "_reach")(ph).max() - curve(n + "_reach")(ph).min()), 3),
            "angle_range_deg": [round(float(curve(n + "_angle")(ph).min()), 1), round(float(curve(n + "_angle")(ph).max()), 1)],
            "angle_cycle_deg": np.round(curve(n + "_angle")((np.linspace(0, 1, 17)[:-1] + zero) % 1.0), 1).tolist()}
    for k in ["trunk_pitch", "neck", "shoulder_bob", "hip_bob", "head_bob"]:
        v = curve(k)((np.linspace(0, 1, 17)[:-1] + zero) % 1.0)
        res[k + ("_deg" if k in ("trunk_pitch", "neck") else "_body")] = np.round(v - v.mean(), 3 if "bob" in k else 2).tolist()   # oscillation only: camera tilt and pan change the mean
    res["fit_error"] = {k: round(fit(t, v, T)[1] ** 0.5, 3) for k, v in sig.items()}
    json.dump(res, open(out, "w"), indent=1)
    print("period", T, "frames =", round(T / fps, 3), "s")
    for n in LEGS: print(n, res["legs"][n]["offset"], res["legs"][n]["duty"], res["legs"][n]["angle_range_deg"])
    for k in ["trunk_pitch_deg","neck_deg","shoulder_bob_body","hip_bob_body","head_bob_body"]: print(k, res[k])

main()
