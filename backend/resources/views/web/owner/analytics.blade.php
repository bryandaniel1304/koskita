@extends('web.layouts.app')

@section('title', 'Analitik -- Portal Pemilik')

@section('content')
<div class="container py-4">
    <div class="d-flex flex-wrap justify-content-between align-items-center gap-2 mb-4">
        <h4 class="fw-bold mb-0">Analitik</h4>
        <a href="{{ route('web.owner.dashboard') }}" class="btn btn-outline-koskita btn-sm">
            <i class="bi bi-arrow-left me-1"></i> Dashboard
        </a>
    </div>

    @unless($hasData)
        <div class="alert alert-light border small"><i class="bi bi-info-circle me-1"></i> Data belum tersedia: kos kamu belum pernah dilihat, difavoritkan, dinilai, atau dibooking. Nilai di bawah masih nol.</div>
    @endunless

    <div class="row g-3 mb-4">
@foreach([['Dilihat', $summary['views']], ['Difavoritkan', $summary['favorites']], ['Jumlah Rating', $summary['ratings']], ['Rata-rata Rating', $summary['avg_rating']]] as [$label, $value])
        <div class="col-6 col-lg-3">
            <div class="card-koskita p-3 text-center h-100">
                <p class="text-muted small mb-1">{{ $label }}</p>
                <h5 class="fw-bold mb-0">{{ $value }}</h5>
            </div>
        </div>
@endforeach
    </div>

    <div class="row g-4">
        <div class="col-lg-6">
            <div class="card-koskita p-4 h-100">
                <h6 class="fw-bold mb-1">Corong Konversi</h6>
                <p class="text-muted small mb-3">Dari dilihat sampai booking dikonfirmasi -- lihat di tahap mana calon penyewa paling sering "hilang".</p>
                <div class="chart-box"><canvas id="funnelChart"></canvas></div>
                <div class="row text-center mt-3 g-2">
                    <div class="col-3">
                        <p class="fw-bold mb-0">{{ $funnel['views'] }}</p>
                        <p class="text-muted small mb-0">Dilihat</p>
                    </div>
                    <div class="col-3">
                        <p class="fw-bold mb-0">{{ $funnel['favorites'] }}</p>
                        <p class="text-muted small mb-0">Difavoritkan</p>
                    </div>
                    <div class="col-3">
                        <p class="fw-bold mb-0">{{ $funnel['bookings_submitted'] }}</p>
                        <p class="text-muted small mb-0">Diajukan</p>
                    </div>
                    <div class="col-3">
                        <p class="fw-bold mb-0">{{ $funnel['bookings_confirmed'] }}</p>
                        <p class="text-muted small mb-0">Dikonfirmasi</p>
                    </div>
                </div>
            </div>
        </div>
        <div class="col-lg-6">
            <div class="card-koskita p-4 h-100">
                <h6 class="fw-bold mb-1">Timeline Okupansi</h6>
                <p class="text-muted small mb-3">Jumlah booking aktif (dikonfirmasi/selesai) yang berlangsung tiap bulan, 6 bulan terakhir.</p>
                <div class="chart-box"><canvas id="occupancyChart"></canvas></div>
            </div>
        </div>
    </div>
</div>

<style>
    /* Tinggi grafik tetap agar tidak berubah-ubah saat jendela diubah ukurannya. */
    .chart-box { position: relative; height: 240px; width: 100%; }
    @media (max-width: 575.98px) { .chart-box { height: 200px; } }
</style>
<script src="https://cdn.jsdelivr.net/npm/chart.js@4.4.0/dist/chart.umd.min.js"></script>
<script>
    new Chart(document.getElementById('funnelChart'), {
        type: 'bar',
        data: {
            labels: ['Dilihat', 'Difavoritkan', 'Diajukan', 'Dikonfirmasi'],
            datasets: [{
                data: [{{ $funnel['views'] }}, {{ $funnel['favorites'] }}, {{ $funnel['bookings_submitted'] }}, {{ $funnel['bookings_confirmed'] }}],
                backgroundColor: ['#355DDB', '#5B7CE8', '#8CA3F0', '#22C55E'],
                borderRadius: 6,
            }]
        },
        options: {
            responsive: true,
            maintainAspectRatio: false,
            indexAxis: 'y',
            plugins: { legend: { display: false } },
            scales: { x: { beginAtZero: true, ticks: { stepSize: 1 } } }
        }
    });

    new Chart(document.getElementById('occupancyChart'), {
        type: 'line',
        data: {
            labels: [@foreach($months as $m) '{{ $m['label'] }}', @endforeach],
            datasets: [{
                label: 'Booking Aktif',
                data: [@foreach($months as $m) {{ $m['count'] }}, @endforeach],
                borderColor: '#355DDB',
                backgroundColor: 'rgba(53,93,219,0.1)',
                fill: true,
                tension: 0.3,
            }]
        },
        options: {
            responsive: true,
            maintainAspectRatio: false,
            plugins: { legend: { display: false } },
            scales: { y: { beginAtZero: true, ticks: { stepSize: 1 } } }
        }
    });
</script>
@endsection
