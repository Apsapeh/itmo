#include "bf16-gemm.hpp"

namespace {

using namespace bf16_gemm;
constexpr int K = 1024;

// Блок потоков считает тайл D 64x64, за один шаг берёт 64 значения по K.
constexpr int TILE = 64;
constexpr int KB = 64;
constexpr int THREADS = 256; // 4 wavefront'а, каждый считает квадрат 32x32

using bf16x4 = __attribute__((ext_vector_type(4))) __bf16;
using f32x4 = __attribute__((ext_vector_type(4))) float;

__global__ void gemm(const Bf16* a, const Bf16* b, const float* c, float* d)
{
    __shared__ bf16x4 lds_a[TILE][KB / 4]; // [строка][k / 4]
    __shared__ bf16x4 lds_b[TILE][KB / 4]; // [столбец][k / 4], B транспонирована

    const int tid = threadIdx.x;
    const int lane = tid % 64;
    const int wave = tid / 64;
    const int row0 = blockIdx.y * TILE;
    const int col0 = blockIdx.x * TILE;
    const int wave_row = (wave / 2) * 32;
    const int wave_col = (wave % 2) * 32;

    // Аккумуляторы: 4 квадрата 16x16, у каждой lane по 4 float на квадрат.
    // lane хранит столбец lane % 16 и строки (lane / 16) * 4 + 0..3.
    f32x4 acc[2][2];
    for (int ti = 0; ti < 2; ++ti) {
        for (int tj = 0; tj < 2; ++tj) {
            const int row = row0 + wave_row + ti * 16 + (lane / 16) * 4;
            const int col = col0 + wave_col + tj * 16 + lane % 16;
            for (int e = 0; e < 4; ++e) {
                acc[ti][tj][e] = c[(row + e) * N + col];
            }
        }
    }

    for (int k0 = 0; k0 < K; k0 += KB) {
        // 1. Загрузка тайлов из глобальной памяти в LDS, по 8 байт за раз.
        for (int i = tid; i < TILE * KB / 4; i += THREADS) {
            const int outer = i / (KB / 4);
            const int inner = i % (KB / 4);

            // A: строка outer, 4 подряд идущих k
            lds_a[outer][inner] = *reinterpret_cast<const bf16x4*>(
                a + (row0 + outer) * K + k0 + inner * 4);

            // B: строка k = outer, 4 подряд идущих столбца
            const bf16x4 v = *reinterpret_cast<const bf16x4*>(
                b + (k0 + outer) * N + col0 + inner * 4);
            for (int e = 0; e < 4; ++e) {
                reinterpret_cast<__bf16*>(&lds_b[inner * 4 + e][0])[outer] = v[e];
            }
        }
        __syncthreads();

        // 2. Вычисления: 4 шага по 16 значений k.
        for (int s = 0; s < KB / 16; ++s) {
            const int kk = s * 4 + lane / 16;
            bf16x4 av[2], bv[2];
            for (int t = 0; t < 2; ++t) {
                av[t] = lds_a[wave_row + t * 16 + lane % 16][kk];
                bv[t] = lds_b[wave_col + t * 16 + lane % 16][kk];
            }
            for (int ti = 0; ti < 2; ++ti) {
                for (int tj = 0; tj < 2; ++tj) {
                    acc[ti][tj] = __builtin_amdgcn_mfma_f32_16x16x16bf16_1k(
                        av[ti], bv[tj], acc[ti][tj], 0, 0, 0);
                }
            }
        }
        // LDS нельзя перезаписывать, пока все не досчитали.
        __syncthreads();
    }

    // 3. Запись результата.
    for (int ti = 0; ti < 2; ++ti) {
        for (int tj = 0; tj < 2; ++tj) {
            const int row = row0 + wave_row + ti * 16 + (lane / 16) * 4;
            const int col = col0 + wave_col + tj * 16 + lane % 16;
            for (int e = 0; e < 4; ++e) {
                d[(row + e) * N + col] = acc[ti][tj][e];
            }
        }
    }
}

void launch(const Bf16* a, const Bf16* b, const float* c, float* d)
{
    static_assert(M % TILE == 0 && N % TILE == 0 && K % KB == 0);
    const dim3 grid(N / TILE, M / TILE);
    gemm<<<grid, THREADS>>>(a, b, c, d);
}

} // namespace

int main()
{
    return bf16_gemm::run<K>("hip-bf16-gemm-mfma", launch);
}
