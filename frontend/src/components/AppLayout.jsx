import { Outlet } from 'react-router-dom'
import Sidebar from './Sidebar'
import Header from './Header'
import './AppLayout.css'

export default function AppLayout() {
  return (
    <div className="layout">
      <Sidebar />
      <main className="layout-main">
        <Header />
        <Outlet />
      </main>
    </div>
  )
}