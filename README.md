# \# 🎓 RanDou Study

# 

# \### Focus. Grow. Achieve.

# 

# RanDou Study is a full-stack mobile application designed to help students improve their productivity, stay focused and build consistent study habits through gamification.

# 

# Developed as part of an Advanced Mobile Development project at \*\*ISET Charguia\*\*.

# 

# \## 👥 Team

# 

# \- Rania Hammami

# \- Douaa Medimagh

# 

# \## ✨ Key Features

# 

# \- Secure registration and login

# \- Focus, Pomodoro and Stopwatch modes

# \- Personalized study statistics and session history

# \- Annual activity heatmap

# \- Individual and collective challenges

# \- Invitations and leaderboards

# \- XP, levels, badges and study streaks

# \- Personalized daily study goals

# \- Notifications and achievement tracking

# \- Light and dark modes

# \- User profile and privacy settings

# \- Offline session synchronization mechanism

# 

# \## 🛠️ Technology Stack

# 

# | Component | Technology |

# |---|---|

# | Frontend | Flutter \& Dart |

# | Backend | ASP.NET Core Web API (.NET 10) |

# | Database | PostgreSQL |

# | ORM | Entity Framework Core |

# | Authentication | JWT |

# | API Documentation | Swagger / OpenAPI |

# | Version Control | Git \& GitHub |

# 

# \## 🏗️ Architecture

# 

# Flutter → REST API → ASP.NET Core → Entity Framework Core → PostgreSQL

# 

# \## 📁 Project Structure

# 

# \- `lib/` — Flutter application

# \- `backend/LolliStudy.Api/` — Backend API and database migrations

# \- `android/` — Android configuration

# \- `ios/` — iOS configuration

# \- `web/` — Web configuration

# 

# \## 🚀 Getting Started

# 

# \### Prerequisites

# 

# \- Flutter SDK

# \- .NET 10 SDK

# \- PostgreSQL

# \- Entity Framework Core CLI

# 

# \### Backend

# 

# &#x20;   cd backend/LolliStudy.Api

# &#x20;   dotnet restore

# 

# Configure the following settings using .NET User Secrets:

# 

# \- ConnectionStrings:DefaultConnection

# \- Jwt:Key (Base64-encoded signing key)

# \- Jwt:Issuer

# \- Jwt:Audience

# 

# Then run:

# 

# &#x20;   dotnet ef database update

# &#x20;   dotnet run

# 

# \- API: http://localhost:5038

# \- Swagger: http://localhost:5038/swagger

# 

# \### Frontend

# 

# From the project root:

# 

# &#x20;   flutter pub get

# &#x20;   flutter run -d chrome --web-port=3000

# 

# \## 📌 Project Status

# 

# Version 1 — MVP.

# 

# Tested primarily in a local development environment. Full mobile and offline validation remains to be completed.

# 

# \## 🔮 Future Improvements

# 

# \- Friends and social interactions

# \- Collaborative study rooms

# \- Real-time chat

# \- Advanced study planner

# \- Music and ambient sounds

# \- AI-powered study assistant

# 

# \---

# 

# 💜 \*\*Small efforts today, great achievements tomorrow.\*\*

