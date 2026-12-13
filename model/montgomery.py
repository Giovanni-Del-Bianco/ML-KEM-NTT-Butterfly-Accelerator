"""
montgomery.py
Modulo per l'aritmetica di Montgomery di ML-KEM (q = 3329, R = 2^16).
"""

# Parametri ML-KEM e Montgomery
Q = 3329
N = 256
ZETA = 17

R_EXP = 16
R = 1 << R_EXP                  # 65536
R_MASK = R - 1                  # 0xFFFF (maschera a 16 bit)

# Inverso modulare: 3329 * 62209 = 1 (mod 65536)
Q_INV_POS = 62209
# Per la riduzione hardware unsigned u = (t + m*q) >> 16 serve -q^(-1) mod 2^16:
# Q_PRIME = 2^16 - 62209 = 3327, tale che t + m*q == 0 (mod 2^16)
Q_PRIME = (R - Q_INV_POS) & R_MASK  # 3327


def to_montgomery(w_std: int) -> int:
    """
    Converte un twiddle factor dal dominio standard al dominio di Montgomery:
    W_Mont = (W_std * 2^16) mod 3329
    """
    if not (0 <= w_std < Q):
        raise ValueError(f"w_std deve essere in [0, {Q-1}], ricevuto: {w_std}")
    return (w_std * R) % Q


def from_montgomery(w_mont: int) -> int:
    """
    Riconverte un valore dal dominio di Montgomery al dominio standard:
    W_std = (W_mont * (2^16)^(-1)) mod 3329
    """
    r_inv_mod_q = pow(R, -1, Q)
    return (w_mont * r_inv_mod_q) % Q


def montgomery_reduce(t: int) -> int:
    """
    Esegue la riduzione di Montgomery bit-accurate come in hardware:
    1. m = (t * Q_PRIME) mod 2^16
    2. u = (t + m * Q) >> 16
    3. T = u - Q se u >= Q, altrimenti u
    """
    if not (0 <= t < Q * R):
        raise ValueError(f"Prodotto t fuori range: {t}")

    # Passo 1: moltiplicazione sui 16 bit bassi (modulo 2^16)
    t_low16 = t & R_MASK
    m = (t_low16 * Q_PRIME) & R_MASK

    # Verifica hardware-accurate: i 16 bit bassi di (t + m * Q) devono essere 0
    numerator = t + (m * Q)
    assert (numerator & R_MASK) == 0, "Errore matematico: i 16 bit bassi non sono zero!"

    # Passo 2: divisione per 2^16 tramite right shift di 16 bit
    u = numerator >> R_EXP

    # Passo 3: sottrazione condizionale finale (constant-time mux in HW)
    t_out = (u - Q) if (u >= Q) else u

    assert 0 <= t_out < Q, f"Risultato T fuori range [0, {Q-1}]: {t_out}"
    return t_out


def montgomery_multiply(b: int, w_mont: int) -> int:
    """
    Calcola MontMul(B, W_Mont) = B * W_Mont * R^(-1) mod Q = (B * W_std) mod Q.
    - B: coefficiente a 12 bit nel dominio standard [0, 3328]
    - W_Mont: twiddle factor a 16 bit nel dominio di Montgomery [0, 3328]
    """
    if not (0 <= b < Q):
        raise ValueError(f"Operando B fuori range [0, {Q-1}]: {b}")
    if not (0 <= w_mont < Q):
        raise ValueError(f"Operando W_Mont fuori range [0, {Q-1}]: {w_mont}")

    # Prodotto a 32 bit
    t = b * w_mont
    return montgomery_reduce(t)


if __name__ == "__main__":
    # Test rapido delle costanti riportate nella Sezione 12 delle specifiche
    w1_mont = to_montgomery(1)
    w17_mont = to_montgomery(ZETA)
    print(f"Mont(1)  = {w1_mont} (Atteso: 2285)")
    print(f"Mont(17) = {w17_mont} (Atteso: 2226)")
    assert w1_mont == 2285
    assert w17_mont == 2226
    print("Self-test montgomery.py completato con successo!")