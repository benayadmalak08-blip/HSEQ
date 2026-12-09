import { createContext, useContext, useState } from 'react'

const AuthContext = createContext(null)

export function AuthProvider({ children }) {
  const [user, setUser] = useState(() => {
    const raw = localStorage.getItem('hseq_user')
    return raw ? JSON.parse(raw) : null
  })

  const saveUser = (u) => {
    setUser(u)
    if (u) localStorage.setItem('hseq_user', JSON.stringify(u))
    else localStorage.removeItem('hseq_user')
  }

  return (
    <AuthContext.Provider value={{ user, setUser: saveUser }}>
      {children}
    </AuthContext.Provider>
  )
}

// eslint-disable-next-line react-refresh/only-export-components
export const useAuth = () => useContext(AuthContext)
