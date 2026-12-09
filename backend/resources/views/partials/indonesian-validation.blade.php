{{-- Gelembung validasi bawaan peramban mengikuti bahasa peramban (sering
     Inggris: "Please fill out this field."). Paksa pesan Indonesia untuk
     isian wajib, terlalu pendek, dan di luar rentang (uji 1.7.7, 9.1.4,
     9.3.3, 9.5.3). --}}
<script>
(function () {
    function messageFor(el) {
        if (el.validity.valueMissing) return 'Isian ini wajib diisi.';
        if (el.validity.tooShort) {
            return 'Isian ini terlalu pendek. Minimal ' + el.minLength + ' karakter.';
        }
        if (el.validity.tooLong) {
            return 'Isian ini terlalu panjang. Maksimal ' + el.maxLength + ' karakter.';
        }
        if (el.validity.rangeUnderflow || el.validity.rangeOverflow) {
            return 'Nilai di luar batas yang diizinkan.';
        }
        if (el.validity.typeMismatch) return 'Format isian tidak sesuai.';
        if (el.validity.patternMismatch) return 'Format isian tidak sesuai.';
        return 'Periksa kembali isian ini.';
    }
    document.addEventListener('invalid', function (event) {
        var el = event.target;
        if (!el || typeof el.setCustomValidity !== 'function') return;
        el.setCustomValidity(messageFor(el));
    }, true);
    document.addEventListener('input', function (event) {
        var el = event.target;
        if (el && typeof el.setCustomValidity === 'function') el.setCustomValidity('');
    }, true);
    document.addEventListener('change', function (event) {
        var el = event.target;
        if (el && typeof el.setCustomValidity === 'function') el.setCustomValidity('');
    }, true);
})();
</script>
