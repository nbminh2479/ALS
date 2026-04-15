export default function OverviewPage() {
  // TODO: Dashboard overview
  // - Tổng số user, lessons, pending reviews, reports
  // - Chart: lessons created per week
  // - Recent activity log
  // - Quick actions based on role
  return (
    <div>
      <h1 className="text-3xl font-bold mb-6">Tổng quan</h1>
      <div className="grid grid-cols-1 md:grid-cols-2 lg:grid-cols-4 gap-6">
        <div className="p-6 bg-white rounded-xl shadow-sm">
          <p className="text-sm text-gray-500">Tổng người dùng</p>
          <p className="text-3xl font-bold">—</p>
        </div>
        <div className="p-6 bg-white rounded-xl shadow-sm">
          <p className="text-sm text-gray-500">Bài học</p>
          <p className="text-3xl font-bold">—</p>
        </div>
        <div className="p-6 bg-white rounded-xl shadow-sm">
          <p className="text-sm text-gray-500">Chờ duyệt</p>
          <p className="text-3xl font-bold">—</p>
        </div>
        <div className="p-6 bg-white rounded-xl shadow-sm">
          <p className="text-sm text-gray-500">Báo cáo</p>
          <p className="text-3xl font-bold">—</p>
        </div>
      </div>
    </div>
  );
}
