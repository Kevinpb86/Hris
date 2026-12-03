'use client';

import React, { useCallback, useEffect, useState } from 'react';
import {
  CalendarClock,
  Camera,
  CheckCircle2,
  Clock,
  Crosshair,
  FileEdit,
  LogIn,
  LogOut,
  MapPin,
  Navigation,
  Settings2,
  ShieldAlert,
  X,
} from 'lucide-react';
import {
  attendanceApi,
  correctionApi,
  formatDateID,
  formatTimeID,
  overtimeApi,
  resolveAssetUrl,
  uploadApi,
} from '@/lib/api';
import {
  calculateDistanceMeters,
  formatDistance,
  getBrowserLocation,
  type GeoCoords,
} from '@/lib/geo';
import { useAuth } from '@/components/AuthProvider';
import type {
  Attendance,
  AttendanceCorrection,
  OfficeLocation,
  OvertimeRequest,
} from '@/types/hris';

export default function AttendancePage() {
  const { user } = useAuth();
  const [items, setItems] = useState<Attendance[]>([]);
  const [overtimes, setOvertimes] = useState<OvertimeRequest[]>([]);
  const [corrections, setCorrections] = useState<AttendanceCorrection[]>([]);
  const [office, setOffice] = useState<OfficeLocation | null>(null);
  const [statusFilter, setStatusFilter] = useState('');
  const [activeTab, setActiveTab] = useState<'logs' | 'overtime' | 'correction'>('logs');
  const [loading, setLoading] = useState(true);
  const [locating, setLocating] = useState(false);
  const [clocking, setClocking] = useState(false);
  const [myCoords, setMyCoords] = useState<GeoCoords | null>(null);
  const [selfieFile, setSelfieFile] = useState<File | null>(null);
  const [feedback, setFeedback] = useState<string | null>(null);
  const [error, setError] = useState<string | null>(null);

  const [showOfficeModal, setShowOfficeModal] = useState(false);
  const [officeForm, setOfficeForm] = useState({
    name: '',
    address: '',
    latitude: '',
    longitude: '',
    radius_meters: '200',
    enforce_geofence: true,
  });

  const [otForm, setOtForm] = useState({
    overtime_date: new Date().toISOString().slice(0, 10),
    start_time: '17:30',
    end_time: '19:30',
    reason: '',
  });

  const [corrForm, setCorrForm] = useState({
    attendance_date: new Date().toISOString().slice(0, 10),
    requested_clock_in: '08:00',
    requested_clock_out: '17:00',
    reason: '',
  });

  const loadData = useCallback(async () => {
    try {
      const [attList, officeData, otList, corrList] = await Promise.all([
        attendanceApi.list({ status: statusFilter }),
        attendanceApi.getOfficeLocation().catch(() => null),
        overtimeApi.list().catch(() => []),
        correctionApi.list().catch(() => []),
      ]);
      setItems(attList);
      setOffice(officeData);
      setOvertimes(otList);
      setCorrections(corrList);
    } catch (err) {
      setError(err instanceof Error ? err.message : 'Gagal memuat data absensi');
    } finally {
      setLoading(false);
    }
  }, [statusFilter]);

  useEffect(() => {
    let active = true;
    Promise.all([
      attendanceApi.list({ status: statusFilter }),
      attendanceApi.getOfficeLocation().catch(() => null),
      overtimeApi.list().catch(() => []),
      correctionApi.list().catch(() => []),
    ])
      .then(([attList, officeData, otList, corrList]) => {
        if (!active) return;
        setItems(attList);
        setOffice(officeData);
        setOvertimes(otList);
        setCorrections(corrList);
      })
      .catch((err) => {
        if (!active) return;
        setError(err instanceof Error ? err.message : 'Gagal memuat data absensi');
      })
      .finally(() => {
        if (active) setLoading(false);
      });
    return () => {
      active = false;
    };
  }, [statusFilter]);

  const handleDetectLocation = async () => {
    setLocating(true);
    setError(null);
    try {
      const coords = await getBrowserLocation();
      setMyCoords(coords);
    } catch (err) {
      setError(err instanceof Error ? err.message : 'Gagal mengambil lokasi GPS');
    } finally {
      setLocating(false);
    }
  };

  const handleClock = async (kind: 'in' | 'out') => {
    setClocking(true);
    setFeedback(null);
    setError(null);
    try {
      if (kind === 'in') {
        let coords: GeoCoords | null = null;
        try {
          coords = await getBrowserLocation();
          setMyCoords(coords);
        } catch (geoErr) {
          if (office?.enforce_geofence) {
            throw geoErr;
          }
        }

        let photoUrl: string | undefined;
        if (selfieFile) {
          const uploaded = await uploadApi.uploadFile(selfieFile);
          photoUrl = uploaded.url;
        }

        const created = await attendanceApi.clockIn({
          lat: coords?.lat,
          lng: coords?.lng,
          photo_url: photoUrl,
          notes: 'Absensi GPS melalui portal web',
        });
        setSelfieFile(null);
        const distMsg =
          created.clock_in_distance_meters !== null &&
          created.clock_in_distance_meters !== undefined
            ? ` (Jarak: ${formatDistance(created.clock_in_distance_meters)})`
            : '';
        setFeedback(`Clock-in berhasil direkam${distMsg}.`);
      } else {
        await attendanceApi.clockOut();
        setFeedback('Clock-out berhasil direkam.');
      }
      await loadData();
    } catch (err) {
      setError(err instanceof Error ? err.message : 'Operasi absensi gagal');
    } finally {
      setClocking(false);
    }
  };

  const handleSubmitOvertime = async (e: React.FormEvent) => {
    e.preventDefault();
    setError(null);
    setFeedback(null);
    try {
      await overtimeApi.create(otForm);
      setOtForm({ ...otForm, reason: '' });
      setFeedback('Pengajuan lembur berhasil dikirim ke alur approval.');
      await loadData();
    } catch (err) {
      setError(err instanceof Error ? err.message : 'Gagal mengajukan lembur');
    }
  };

  const runCancel = async (
    action: () => Promise<unknown>,
    successMsg: string,
    fallbackErr: string
  ) => {
    setError(null);
    setFeedback(null);
    try {
      await action();
      setFeedback(successMsg);
      await loadData();
    } catch (err) {
      setError(err instanceof Error ? err.message : fallbackErr);
    }
  };

  const handleCancelOvertime = (id: number) =>
    runCancel(
      () => overtimeApi.cancel(id),
      'Pengajuan lembur dibatalkan.',
      'Gagal membatalkan lembur'
    );

  const handleCancelCorrection = (id: number) =>
    runCancel(
      () => correctionApi.cancel(id),
      'Pengajuan koreksi absensi dibatalkan.',
      'Gagal membatalkan koreksi absensi'
    );

  const handleSubmitCorrection = async (e: React.FormEvent) => {
    e.preventDefault();
    setError(null);
    setFeedback(null);
    try {
      await correctionApi.create({
        attendance_date: corrForm.attendance_date,
        requested_clock_in: corrForm.requested_clock_in,
        requested_clock_out: corrForm.requested_clock_out || null,
        reason: corrForm.reason,
      });
      setCorrForm({ ...corrForm, reason: '' });
      setFeedback('Pengajuan koreksi absensi berhasil dikirim.');
      await loadData();
    } catch (err) {
      setError(err instanceof Error ? err.message : 'Gagal mengajukan koreksi absensi');
    }
  };

  const openEditOffice = () => {
    if (!office) return;
    setOfficeForm({
      name: office.name,
      address: office.address || '',
      latitude: String(office.latitude),
      longitude: String(office.longitude),
      radius_meters: String(office.radius_meters),
      enforce_geofence: office.enforce_geofence,
    });
    setShowOfficeModal(true);
  };

  const handleFillOfficeWithMyGPS = async () => {
    setError(null);
    try {
      const coords = await getBrowserLocation();
      setMyCoords(coords);
      setOfficeForm((prev) => ({
        ...prev,
        latitude: String(coords.lat),
        longitude: String(coords.lng),
      }));
    } catch (err) {
      setError(err instanceof Error ? err.message : 'Gagal membaca GPS perangkat');
    }
  };

  const handleSaveOffice = async (e: React.FormEvent) => {
    e.preventDefault();
    setError(null);
    setFeedback(null);
    try {
      const updated = await attendanceApi.updateOfficeLocation({
        name: officeForm.name,
        address: officeForm.address || undefined,
        latitude: Number(officeForm.latitude),
        longitude: Number(officeForm.longitude),
        radius_meters: Number(officeForm.radius_meters),
        enforce_geofence: officeForm.enforce_geofence,
      });
      setOffice(updated);
      setShowOfficeModal(false);
      setFeedback('Pengaturan titik lokasi & radius kantor berhasil diperbarui.');
    } catch (err) {
      setError(err instanceof Error ? err.message : 'Gagal menyimpan pengaturan kantor');
    }
  };

  const previewDistance =
    myCoords && office
      ? calculateDistanceMeters(
          myCoords.lat,
          myCoords.lng,
          office.latitude,
          office.longitude
        )
      : null;

  const isInsideRadius =
    previewDistance !== null && office ? previewDistance <= office.radius_meters : null;

  return (
    <div className="space-y-6">
      <div className="flex flex-col sm:flex-row sm:items-center sm:justify-between gap-4">
        <div>
          <h1 className="text-xl font-bold text-slate-900 flex items-center gap-2">
            <CalendarClock className="w-5 h-5 text-indigo-600" />
            Absensi, Geofencing, Lembur & Koreksi
          </h1>
          <p className="text-sm text-slate-500">
            Validasi GPS + selfie check-in, pengajuan lembur, dan koreksi jam kerja.
          </p>
        </div>

        <div className="flex flex-wrap items-center gap-2.5">
          <label className="inline-flex items-center gap-1.5 bg-white border border-slate-300 hover:bg-slate-50 text-slate-700 text-xs font-semibold px-3.5 py-2.5 rounded-xl cursor-pointer">
            <Camera className="w-4 h-4 text-indigo-600" />
            <span>{selfieFile ? selfieFile.name.slice(0, 16) : 'Selfie (Opsional)'}</span>
            <input
              type="file"
              accept="image/*"
              capture="user"
              className="hidden"
              onChange={(e) => setSelfieFile(e.target.files?.[0] || null)}
            />
          </label>
          <button
            type="button"
            disabled={clocking}
            onClick={() => handleClock('in')}
            className="inline-flex items-center gap-2 bg-indigo-600 hover:bg-indigo-700 disabled:opacity-60 text-white text-sm font-semibold px-4 py-2.5 rounded-xl cursor-pointer"
          >
            <LogIn className="w-4 h-4" />
            {clocking ? 'Memvalidasi...' : 'Clock In (GPS)'}
          </button>
          <button
            type="button"
            disabled={clocking}
            onClick={() => handleClock('out')}
            className="inline-flex items-center gap-2 bg-white border border-slate-300 hover:bg-slate-50 disabled:opacity-60 text-slate-800 text-sm font-semibold px-4 py-2.5 rounded-xl cursor-pointer"
          >
            <LogOut className="w-4 h-4" />
            Clock Out
          </button>
        </div>
      </div>

      {feedback && (
        <div className="rounded-xl bg-emerald-50 border border-emerald-200 text-emerald-800 px-4 py-3 text-sm">
          {feedback}
        </div>
      )}
      {error && (
        <div className="rounded-xl bg-rose-50 border border-rose-200 text-rose-800 px-4 py-3 text-sm">
          {error}
        </div>
      )}

      {/* GPS & Office Geofence Card */}
      <div className="bg-white rounded-2xl border border-slate-200 p-5 shadow-xs grid grid-cols-1 lg:grid-cols-3 gap-5">
        <div className="lg:col-span-2 space-y-2">
          <div className="flex flex-wrap items-center gap-2">
            <span className="inline-flex items-center gap-1.5 text-xs font-semibold px-2.5 py-1 rounded-full bg-indigo-50 text-indigo-700">
              <MapPin className="w-3.5 h-3.5" />
              {office?.name || 'Kantor Pusat'}
            </span>
            <span
              className={`inline-flex items-center gap-1 text-xs font-semibold px-2.5 py-1 rounded-full ${
                office?.enforce_geofence
                  ? 'bg-amber-50 text-amber-700'
                  : 'bg-slate-100 text-slate-600'
              }`}
            >
              {office?.enforce_geofence
                ? `Wajib Dalam Radius ≤ ${office.radius_meters} m`
                : 'Mode Fleksibel (WFH Diizinkan)'}
            </span>
          </div>

          <p className="text-sm text-slate-600">
            {office?.address || 'Koordinat kantor aktif untuk validasi kehadiran.'}
          </p>
          {office && (
            <p className="text-xs font-mono text-slate-500">
              Titik Kantor: {office.latitude}, {office.longitude} · Radius:{' '}
              {office.radius_meters} meter
            </p>
          )}

          {myCoords && (
            <div
              className={`mt-3 rounded-xl p-3 border text-xs flex flex-wrap items-center justify-between gap-2 ${
                isInsideRadius
                  ? 'bg-emerald-50 border-emerald-200 text-emerald-800'
                  : 'bg-rose-50 border-rose-200 text-rose-800'
              }`}
            >
              <div className="flex items-center gap-2">
                {isInsideRadius ? (
                  <CheckCircle2 className="w-4 h-4 shrink-0" />
                ) : (
                  <ShieldAlert className="w-4 h-4 shrink-0" />
                )}
                <span>
                  Posisi Anda:{' '}
                  <strong className="font-mono">
                    {myCoords.lat}, {myCoords.lng}
                  </strong>
                  {myCoords.accuracy ? ` (±${myCoords.accuracy} m)` : ''}
                  {previewDistance !== null && (
                    <>
                      {' '}
                      · Jarak ke kantor: <strong>{formatDistance(previewDistance)}</strong> (
                      {isInsideRadius ? 'Dalam Radius' : 'Di Luar Radius'})
                    </>
                  )}
                </span>
              </div>
              <a
                href={`https://www.openstreetmap.org/?mlat=${myCoords.lat}&mlon=${myCoords.lng}#map=17/${myCoords.lat}/${myCoords.lng}`}
                target="_blank"
                rel="noreferrer"
                className="underline font-semibold"
              >
                Lihat Peta
              </a>
            </div>
          )}
        </div>

        <div className="flex flex-col justify-center gap-2.5 lg:border-l lg:border-slate-100 lg:pl-5">
          <button
            type="button"
            disabled={locating}
            onClick={handleDetectLocation}
            className="w-full inline-flex items-center justify-center gap-2 bg-slate-100 hover:bg-slate-200 text-slate-800 text-xs font-semibold px-4 py-2.5 rounded-xl cursor-pointer"
          >
            <Navigation className="w-4 h-4 text-indigo-600" />
            {locating ? 'Mendeteksi GPS...' : 'Cek Lokasi GPS Saya'}
          </button>

          {user?.role === 'hr_admin' && office && (
            <button
              type="button"
              onClick={openEditOffice}
              className="w-full inline-flex items-center justify-center gap-2 bg-white border border-slate-300 hover:bg-slate-50 text-slate-700 text-xs font-semibold px-4 py-2.5 rounded-xl cursor-pointer"
            >
              <Settings2 className="w-4 h-4 text-slate-500" />
              Atur Titik & Radius Kantor
            </button>
          )}
        </div>
      </div>

      {/* Sub-Tabs */}
      <div className="inline-flex bg-white border border-slate-200 rounded-xl p-1">
        <button
          type="button"
          onClick={() => setActiveTab('logs')}
          className={`px-3.5 py-2 rounded-lg text-xs font-semibold cursor-pointer ${
            activeTab === 'logs'
              ? 'bg-indigo-600 text-white'
              : 'text-slate-600 hover:bg-slate-100'
          }`}
        >
          Log Absensi ({items.length})
        </button>
        <button
          type="button"
          onClick={() => setActiveTab('overtime')}
          className={`px-3.5 py-2 rounded-lg text-xs font-semibold cursor-pointer ${
            activeTab === 'overtime'
              ? 'bg-indigo-600 text-white'
              : 'text-slate-600 hover:bg-slate-100'
          }`}
        >
          Pengajuan Lembur ({overtimes.length})
        </button>
        <button
          type="button"
          onClick={() => setActiveTab('correction')}
          className={`px-3.5 py-2 rounded-lg text-xs font-semibold cursor-pointer ${
            activeTab === 'correction'
              ? 'bg-indigo-600 text-white'
              : 'text-slate-600 hover:bg-slate-100'
          }`}
        >
          Koreksi Absensi ({corrections.length})
        </button>
      </div>

      {activeTab === 'logs' && (
        <>
          <div className="bg-white rounded-2xl border border-slate-200 p-4 flex items-center justify-between">
            <span className="text-sm font-medium text-slate-600">
              Menampilkan {items.length} catatan absensi terbaru
            </span>
            <select
              value={statusFilter}
              onChange={(e) => setStatusFilter(e.target.value)}
              className="px-3.5 py-2 rounded-xl border border-slate-300 text-sm bg-white"
            >
              <option value="">Semua Status</option>
              <option value="present">Present (Tepat Waktu)</option>
              <option value="late">Late (Terlambat)</option>
              <option value="leave">Leave (Cuti)</option>
            </select>
          </div>

          <div className="bg-white rounded-2xl border border-slate-200 overflow-hidden shadow-xs">
            <div className="overflow-x-auto">
              <table className="w-full text-sm">
                <thead className="bg-slate-50 border-b border-slate-200 text-left text-xs text-slate-500 uppercase">
                  <tr>
                    <th className="px-5 py-3.5 font-semibold">Karyawan</th>
                    <th className="px-5 py-3.5 font-semibold">Tanggal</th>
                    <th className="px-5 py-3.5 font-semibold">Clock In / Out</th>
                    <th className="px-5 py-3.5 font-semibold">Lokasi & Selfie</th>
                    <th className="px-5 py-3.5 font-semibold">Durasi / Lembur</th>
                    <th className="px-5 py-3.5 font-semibold">Status</th>
                  </tr>
                </thead>
                <tbody className="divide-y divide-slate-100">
                  {loading ? (
                    <tr>
                      <td colSpan={6} className="px-5 py-10 text-center text-slate-500">
                        Memuat data absensi...
                      </td>
                    </tr>
                  ) : (
                    items.map((att) => {
                      const selfieUrl = resolveAssetUrl(att.clock_in_photo_url);
                      return (
                        <tr key={att.id} className="hover:bg-slate-50/70">
                          <td className="px-5 py-3.5">
                            <p className="font-semibold text-slate-900">
                              {att.employee?.full_name || `#${att.employee_id}`}
                            </p>
                            <p className="text-xs text-slate-500">
                              {att.employee?.department?.name || '-'}
                            </p>
                          </td>
                          <td className="px-5 py-3.5 text-slate-600">
                            {formatDateID(att.attendance_date)}
                          </td>
                          <td className="px-5 py-3.5 font-mono text-xs text-slate-800">
                            {formatTimeID(att.clock_in)} → {formatTimeID(att.clock_out)}
                          </td>
                          <td className="px-5 py-3.5 text-xs">
                            <div className="space-y-0.5">
                              {att.clock_in_lat != null && att.clock_in_lng != null ? (
                                <a
                                  href={`https://www.openstreetmap.org/?mlat=${att.clock_in_lat}&mlon=${att.clock_in_lng}#map=17/${att.clock_in_lat}/${att.clock_in_lng}`}
                                  target="_blank"
                                  rel="noreferrer"
                                  className="inline-flex items-center gap-1 font-semibold text-indigo-700 hover:underline"
                                >
                                  <MapPin className="w-3 h-3" />
                                  {att.clock_in_distance_meters != null
                                    ? `${formatDistance(att.clock_in_distance_meters)} dari kantor`
                                    : 'GPS Tercatat'}
                                </a>
                              ) : (
                                <span className="text-slate-400">
                                  {att.clock_in_ip ? `IP: ${att.clock_in_ip}` : '-'}
                                </span>
                              )}
                              {selfieUrl && (
                                <div>
                                  <a
                                    href={selfieUrl}
                                    target="_blank"
                                    rel="noreferrer"
                                    className="inline-flex items-center gap-1 text-[11px] font-semibold text-emerald-700 hover:underline"
                                  >
                                    <Camera className="w-3 h-3" />
                                    Lihat Selfie
                                  </a>
                                </div>
                              )}
                            </div>
                          </td>
                          <td className="px-5 py-3.5 text-xs text-slate-600">
                            {(att.work_minutes / 60).toFixed(1)} jam
                            {att.overtime_minutes > 0 && (
                              <span className="ml-1.5 text-indigo-600 font-semibold">
                                (+{att.overtime_minutes}m OT)
                              </span>
                            )}
                          </td>
                          <td className="px-5 py-3.5">
                            <span
                              className={`inline-flex px-2.5 py-0.5 rounded-full text-xs font-semibold ${
                                att.status === 'present'
                                  ? 'bg-emerald-100 text-emerald-700'
                                  : att.status === 'late'
                                  ? 'bg-amber-100 text-amber-700'
                                  : 'bg-sky-100 text-sky-700'
                              }`}
                            >
                              {att.status}
                            </span>
                          </td>
                        </tr>
                      );
                    })
                  )}
                </tbody>
              </table>
            </div>
          </div>
        </>
      )}

      {activeTab === 'overtime' && (
        <div className="grid grid-cols-1 lg:grid-cols-3 gap-6">
          <form
            onSubmit={handleSubmitOvertime}
            className="bg-white rounded-2xl border border-slate-200 p-5 shadow-xs space-y-3.5 h-fit"
          >
            <h3 className="font-bold text-slate-900 flex items-center gap-2">
              <Clock className="w-4 h-4 text-indigo-600" />
              Ajukan Lembur
            </h3>
            <div>
              <label className="block text-xs font-semibold text-slate-600 mb-1">
                Tanggal Lembur
              </label>
              <input
                type="date"
                required
                value={otForm.overtime_date}
                onChange={(e) => setOtForm({ ...otForm, overtime_date: e.target.value })}
                className="w-full px-3 py-2 rounded-xl border border-slate-300 text-sm"
              />
            </div>
            <div className="grid grid-cols-2 gap-3">
              <div>
                <label className="block text-xs font-semibold text-slate-600 mb-1">
                  Mulai
                </label>
                <input
                  type="time"
                  required
                  value={otForm.start_time}
                  onChange={(e) => setOtForm({ ...otForm, start_time: e.target.value })}
                  className="w-full px-3 py-2 rounded-xl border border-slate-300 text-sm"
                />
              </div>
              <div>
                <label className="block text-xs font-semibold text-slate-600 mb-1">
                  Selesai
                </label>
                <input
                  type="time"
                  required
                  value={otForm.end_time}
                  onChange={(e) => setOtForm({ ...otForm, end_time: e.target.value })}
                  className="w-full px-3 py-2 rounded-xl border border-slate-300 text-sm"
                />
              </div>
            </div>
            <div>
              <label className="block text-xs font-semibold text-slate-600 mb-1">
                Alasan / Pekerjaan Lembur
              </label>
              <textarea
                required
                minLength={5}
                rows={3}
                value={otForm.reason}
                onChange={(e) => setOtForm({ ...otForm, reason: e.target.value })}
                placeholder="Contoh: Deploy rilis akhir bulan..."
                className="w-full px-3 py-2 rounded-xl border border-slate-300 text-sm"
              />
            </div>
            <button
              type="submit"
              className="w-full bg-indigo-600 hover:bg-indigo-700 text-white text-sm font-semibold py-2.5 rounded-xl cursor-pointer"
            >
              Kirim Pengajuan Lembur
            </button>
          </form>

          <div className="lg:col-span-2 bg-white rounded-2xl border border-slate-200 overflow-hidden shadow-xs">
            <div className="p-5 border-b border-slate-200">
              <h3 className="font-bold text-slate-900">Riwayat Pengajuan Lembur</h3>
            </div>
            <div className="divide-y divide-slate-100">
              {overtimes.length === 0 ? (
                <p className="p-8 text-center text-sm text-slate-500">
                  Belum ada pengajuan lembur.
                </p>
              ) : (
                overtimes.map((ot) => (
                  <div key={ot.id} className="p-4 flex items-center justify-between gap-4">
                    <div>
                      <p className="font-semibold text-slate-900 text-sm">
                        {formatDateID(ot.overtime_date)} · {ot.start_time.slice(0, 5)} –{' '}
                        {ot.end_time.slice(0, 5)} ({ot.duration_minutes} menit)
                      </p>
                      <p className="text-xs text-slate-500 mt-0.5">{ot.reason}</p>
                      {ot.decision_comment && (
                        <p className="text-xs text-indigo-700 mt-1">
                          Catatan Approval: {ot.decision_comment}
                        </p>
                      )}
                    </div>
                    <div className="flex items-center gap-2">
                      <span className="px-2.5 py-0.5 rounded-full text-xs font-semibold bg-indigo-50 text-indigo-700">
                        {ot.status}
                      </span>
                      {(ot.status === 'pending_manager' || ot.status === 'pending_hr') && (
                        <button
                          type="button"
                          onClick={() => handleCancelOvertime(ot.id)}
                          className="text-xs font-semibold text-rose-600 hover:underline cursor-pointer"
                        >
                          Batalkan
                        </button>
                      )}
                    </div>
                  </div>
                ))
              )}
            </div>
          </div>
        </div>
      )}

      {activeTab === 'correction' && (
        <div className="grid grid-cols-1 lg:grid-cols-3 gap-6">
          <form
            onSubmit={handleSubmitCorrection}
            className="bg-white rounded-2xl border border-slate-200 p-5 shadow-xs space-y-3.5 h-fit"
          >
            <h3 className="font-bold text-slate-900 flex items-center gap-2">
              <FileEdit className="w-4 h-4 text-indigo-600" />
              Ajukan Koreksi Absensi
            </h3>
            <div>
              <label className="block text-xs font-semibold text-slate-600 mb-1">
                Tanggal Absensi
              </label>
              <input
                type="date"
                required
                value={corrForm.attendance_date}
                onChange={(e) =>
                  setCorrForm({ ...corrForm, attendance_date: e.target.value })
                }
                className="w-full px-3 py-2 rounded-xl border border-slate-300 text-sm"
              />
            </div>
            <div className="grid grid-cols-2 gap-3">
              <div>
                <label className="block text-xs font-semibold text-slate-600 mb-1">
                  Jam Masuk
                </label>
                <input
                  type="time"
                  required
                  value={corrForm.requested_clock_in}
                  onChange={(e) =>
                    setCorrForm({ ...corrForm, requested_clock_in: e.target.value })
                  }
                  className="w-full px-3 py-2 rounded-xl border border-slate-300 text-sm"
                />
              </div>
              <div>
                <label className="block text-xs font-semibold text-slate-600 mb-1">
                  Jam Pulang
                </label>
                <input
                  type="time"
                  value={corrForm.requested_clock_out}
                  onChange={(e) =>
                    setCorrForm({ ...corrForm, requested_clock_out: e.target.value })
                  }
                  className="w-full px-3 py-2 rounded-xl border border-slate-300 text-sm"
                />
              </div>
            </div>
            <div>
              <label className="block text-xs font-semibold text-slate-600 mb-1">
                Alasan Koreksi
              </label>
              <textarea
                required
                minLength={5}
                rows={3}
                value={corrForm.reason}
                onChange={(e) => setCorrForm({ ...corrForm, reason: e.target.value })}
                placeholder="Contoh: Lupa melakukan clock-out saat pulang..."
                className="w-full px-3 py-2 rounded-xl border border-slate-300 text-sm"
              />
            </div>
            <button
              type="submit"
              className="w-full bg-indigo-600 hover:bg-indigo-700 text-white text-sm font-semibold py-2.5 rounded-xl cursor-pointer"
            >
              Kirim Koreksi Absensi
            </button>
          </form>

          <div className="lg:col-span-2 bg-white rounded-2xl border border-slate-200 overflow-hidden shadow-xs">
            <div className="p-5 border-b border-slate-200">
              <h3 className="font-bold text-slate-900">Riwayat Koreksi Absensi</h3>
            </div>
            <div className="divide-y divide-slate-100">
              {corrections.length === 0 ? (
                <p className="p-8 text-center text-sm text-slate-500">
                  Belum ada pengajuan koreksi absensi.
                </p>
              ) : (
                corrections.map((ac) => (
                  <div key={ac.id} className="p-4 flex items-center justify-between gap-4">
                    <div>
                      <p className="font-semibold text-slate-900 text-sm">
                        {formatDateID(ac.attendance_date)} ·{' '}
                        {formatTimeID(ac.requested_clock_in)} →{' '}
                        {formatTimeID(ac.requested_clock_out)}
                      </p>
                      <p className="text-xs text-slate-500 mt-0.5">{ac.reason}</p>
                      {ac.decision_comment && (
                        <p className="text-xs text-indigo-700 mt-1">
                          Catatan Approval: {ac.decision_comment}
                        </p>
                      )}
                    </div>
                    <div className="flex items-center gap-2">
                      <span className="px-2.5 py-0.5 rounded-full text-xs font-semibold bg-indigo-50 text-indigo-700">
                        {ac.status}
                      </span>
                      {(ac.status === 'pending_manager' || ac.status === 'pending_hr') && (
                        <button
                          type="button"
                          onClick={() => handleCancelCorrection(ac.id)}
                          className="text-xs font-semibold text-rose-600 hover:underline cursor-pointer"
                        >
                          Batalkan
                        </button>
                      )}
                    </div>
                  </div>
                ))
              )}
            </div>
          </div>
        </div>
      )}

      {/* Edit Office Geofence Modal (HR Admin) */}
      {showOfficeModal && (
        <div className="fixed inset-0 z-50 bg-slate-900/50 flex items-center justify-center p-4">
          <div className="bg-white rounded-2xl max-w-md w-full p-6 shadow-xl space-y-4">
            <div className="flex items-center justify-between">
              <h3 className="text-lg font-bold text-slate-900">
                Pengaturan Geofencing Kantor
              </h3>
              <button
                type="button"
                onClick={() => setShowOfficeModal(false)}
                className="p-1.5 rounded-lg text-slate-400 hover:bg-slate-100"
              >
                <X className="w-5 h-5" />
              </button>
            </div>

            <form onSubmit={handleSaveOffice} className="space-y-3.5">
              <div>
                <label className="block text-xs font-semibold text-slate-600 mb-1">
                  Nama Lokasi Kantor
                </label>
                <input
                  required
                  value={officeForm.name}
                  onChange={(e) => setOfficeForm({ ...officeForm, name: e.target.value })}
                  className="w-full px-3 py-2 rounded-xl border border-slate-300 text-sm"
                />
              </div>

              <div>
                <label className="block text-xs font-semibold text-slate-600 mb-1">
                  Alamat
                </label>
                <input
                  value={officeForm.address}
                  onChange={(e) =>
                    setOfficeForm({ ...officeForm, address: e.target.value })
                  }
                  className="w-full px-3 py-2 rounded-xl border border-slate-300 text-sm"
                />
              </div>

              <div className="grid grid-cols-2 gap-3">
                <div>
                  <label className="block text-xs font-semibold text-slate-600 mb-1">
                    Latitude
                  </label>
                  <input
                    type="number"
                    step="any"
                    required
                    value={officeForm.latitude}
                    onChange={(e) =>
                      setOfficeForm({ ...officeForm, latitude: e.target.value })
                    }
                    className="w-full px-3 py-2 rounded-xl border border-slate-300 text-sm font-mono"
                  />
                </div>
                <div>
                  <label className="block text-xs font-semibold text-slate-600 mb-1">
                    Longitude
                  </label>
                  <input
                    type="number"
                    step="any"
                    required
                    value={officeForm.longitude}
                    onChange={(e) =>
                      setOfficeForm({ ...officeForm, longitude: e.target.value })
                    }
                    className="w-full px-3 py-2 rounded-xl border border-slate-300 text-sm font-mono"
                  />
                </div>
              </div>

              <button
                type="button"
                onClick={handleFillOfficeWithMyGPS}
                className="w-full inline-flex items-center justify-center gap-1.5 bg-indigo-50 hover:bg-indigo-100 text-indigo-700 text-xs font-semibold py-2 rounded-xl cursor-pointer"
              >
                <Crosshair className="w-3.5 h-3.5" />
                Gunakan Lokasi GPS Saya Saat Ini
              </button>

              <div>
                <label className="block text-xs font-semibold text-slate-600 mb-1">
                  Radius Maksimal (meter)
                </label>
                <input
                  type="number"
                  min={20}
                  max={50000}
                  required
                  value={officeForm.radius_meters}
                  onChange={(e) =>
                    setOfficeForm({ ...officeForm, radius_meters: e.target.value })
                  }
                  className="w-full px-3 py-2 rounded-xl border border-slate-300 text-sm"
                />
              </div>

              <label className="flex items-center gap-2.5 text-sm text-slate-700 cursor-pointer pt-1">
                <input
                  type="checkbox"
                  checked={officeForm.enforce_geofence}
                  onChange={(e) =>
                    setOfficeForm({ ...officeForm, enforce_geofence: e.target.checked })
                  }
                  className="rounded border-slate-300 text-indigo-600"
                />
                <span>Tolak Clock-In jika berada di luar radius kantor</span>
              </label>

              <div className="flex justify-end gap-2 pt-2">
                <button
                  type="button"
                  onClick={() => setShowOfficeModal(false)}
                  className="px-4 py-2 rounded-xl border border-slate-300 text-sm font-semibold"
                >
                  Batal
                </button>
                <button
                  type="submit"
                  className="px-4 py-2 rounded-xl bg-indigo-600 hover:bg-indigo-700 text-white text-sm font-semibold cursor-pointer"
                >
                  Simpan Pengaturan
                </button>
              </div>
            </form>
          </div>
        </div>
      )}
    </div>
  );
}
