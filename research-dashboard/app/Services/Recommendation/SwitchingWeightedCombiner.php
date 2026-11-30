<?php

namespace App\Services\Recommendation;

/**
 * Port dari backend/app/Services/Recommendation/SwitchingWeightedCombiner.php
 * (skripsi subbab 2.2.3 & 2.9.1). Alpha sengaja tetap bisa diganti-ganti
 * lewat constructor -- dashboard ini justru dipakai untuk BEREKSPERIMEN
 * mencari alpha optimal (lihat EvaluationService::compareAlphas()). Production
 * semula memakai 0.6 (skripsi subbab 4.3.4); setelah eksperimen variasi alpha
 * pada data responden, bobot dasar diubah menjadi 0.8.
 */
class SwitchingWeightedCombiner
{
    public function __construct(protected float $alpha = 0.8)
    {
    }

    public function baseAlpha(): float
    {
        return $this->alpha;
    }

    public function effectiveAlpha(bool $isColdStart): float
    {
        return $isColdStart ? 1.0 : $this->alpha;
    }

    public function combine(float $scoreCB, float $scoreCF, bool $isColdStart): float
    {
        $alpha = $this->effectiveAlpha($isColdStart);

        return ($alpha * $scoreCB) + ((1.0 - $alpha) * $scoreCF);
    }
}
