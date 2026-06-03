using System;
using System.Collections.Generic;
using System.Data.SqlClient;
using System.Linq;
using System.Net;
using System.Text;
using System.Text.Json;
using System.Text.Json.Serialization;
using System.Threading.Tasks;

namespace RoyalCowFarmAPI
{
    public class Program
    {
        private static HttpListener listener;
        private const string connectionString = "Server=.;Database=royal_cow_farm;User Id=sa;Password=12345;";
        private const int port = 3000;

        public static void Main(string[] args)
        {
            Console.WriteLine("Royal Cow Farm API Server");
            Console.WriteLine("========================");
            Console.WriteLine($"Starting server on http://localhost:{port}");
            
            listener = new HttpListener();
            listener.Prefixes.Add($"http://localhost:{port}/");
            
            try
            {
                listener.Start();
                Console.WriteLine("Server started successfully!");
                HandleRequests();
            }
            catch (HttpListenerException ex)
            {
                Console.WriteLine($"Error starting server: {ex.Message}");
                Console.WriteLine("Make sure port 3000 is available or run as administrator.");
            }
        }

        private static void HandleRequests()
        {
            while (true)
            {
                HttpListenerContext context = listener.GetContext();
                Task.Run(() => ProcessRequest(context));
            }
        }

        private static void ProcessRequest(HttpListenerContext context)
        {
            try
            {
                string path = context.Request.Url.AbsolutePath;
                string method = context.Request.HttpMethod;
                
                // Enable CORS
                context.Response.AddHeader("Access-Control-Allow-Origin", "*");
                context.Response.AddHeader("Access-Control-Allow-Methods", "GET, POST, OPTIONS");
                context.Response.AddHeader("Access-Control-Allow-Headers", "Content-Type");

                if (method == "OPTIONS")
                {
                    context.Response.StatusCode = 200;
                    context.Response.Close();
                    return;
                }

                string response = "";

                if (path == "/health")
                {
                    response = JsonSerializer.Serialize(new { status = "API is running" });
                }
                else if (path == "/api/dashboard")
                {
                    response = GetDashboard();
                }
                else if (path == "/api/breeds")
                {
                    response = GetBreeds();
                }
                else if (path == "/api/cattle")
                {
                    if (method == "GET")
                        response = GetCattle();
                    else if (method == "POST")
                        response = AddCattle(context);
                }
                else if (path == "/api/orders")
                {
                    if (method == "GET")
                        response = GetOrders();
                    else if (method == "POST")
                        response = AddOrder(context);
                }
                else if (path == "/api/vaccine-schedules")
                {
                    response = GetVaccineSchedules();
                }
                else if (path == "/api/partners")
                {
                    response = GetPartners();
                }
                else
                {
                    context.Response.StatusCode = 404;
                    response = JsonSerializer.Serialize(new { error = "Endpoint not found" });
                }

                byte[] buffer = Encoding.UTF8.GetBytes(response);
                context.Response.ContentType = "application/json";
                context.Response.ContentLength64 = buffer.Length;
                context.Response.OutputStream.Write(buffer, 0, buffer.Length);
                context.Response.Close();
            }
            catch (Exception ex)
            {
                Console.WriteLine($"Error: {ex.Message}");
                try
                {
                    string error = JsonSerializer.Serialize(new { error = ex.Message });
                    byte[] buffer = Encoding.UTF8.GetBytes(error);
                    context.Response.StatusCode = 500;
                    context.Response.ContentType = "application/json";
                    context.Response.ContentLength64 = buffer.Length;
                    context.Response.OutputStream.Write(buffer, 0, buffer.Length);
                    context.Response.Close();
                }
                catch { }
            }
        }

        private static string GetDashboard()
        {
            try
            {
                using (SqlConnection conn = new SqlConnection(connectionString))
                {
                    conn.Open();
                    var revenue = ExecuteScalar(conn, "SELECT current_amount FROM dbo.revenue");
                    var cattleCount = ExecuteScalar(conn, "SELECT SUM(quantity) FROM dbo.breed_counts");
                    var ordersCount = ExecuteScalar(conn, "SELECT COUNT(*) FROM dbo.orders");
                    var partnersCount = ExecuteScalar(conn, "SELECT COUNT(*) FROM dbo.partners");

                    return JsonSerializer.Serialize(new
                    {
                        revenue = revenue ?? 0,
                        totalCattle = cattleCount ?? 0,
                        orders = ordersCount ?? 0,
                        partners = partnersCount ?? 0
                    });
                }
            }
            catch (Exception ex)
            {
                return JsonSerializer.Serialize(new { error = ex.Message });
            }
        }

        private static string GetCattle()
        {
            try
            {
                using (SqlConnection conn = new SqlConnection(connectionString))
                {
                    conn.Open();
                    SqlCommand cmd = new SqlCommand(
                        @"SELECT cr.tag, b.name as breed, cr.weight, cr.health, cr.status, cr.inspected_date
                          FROM dbo.cattle_records cr
                          JOIN dbo.breeds b ON cr.breed_id = b.id", conn);

                    List<object> records = new List<object>();
                    using (SqlDataReader reader = cmd.ExecuteReader())
                    {
                        while (reader.Read())
                        {
                            records.Add(new
                            {
                                tag = reader["tag"].ToString(),
                                breed = reader["breed"].ToString(),
                                weight = reader["weight"].ToString(),
                                health = reader["health"].ToString(),
                                status = reader["status"].ToString(),
                                inspected_date = reader["inspected_date"].ToString()
                            });
                        }
                    }
                    return JsonSerializer.Serialize(records);
                }
            }
            catch (Exception ex)
            {
                return JsonSerializer.Serialize(new { error = ex.Message });
            }
        }

        private static string AddCattle(HttpListenerContext context)
        {
            try
            {
                using (StreamReader reader = new StreamReader(context.Request.InputStream))
                {
                    string body = reader.ReadToEnd();
                    var options = new JsonSerializerOptions { PropertyNameCaseInsensitive = true };
                    var data = JsonSerializer.Deserialize<dynamic>(body, options);

                    using (SqlConnection conn = new SqlConnection(connectionString))
                    {
                        conn.Open();

                        // Get breed ID
                        SqlCommand breedCmd = new SqlCommand("SELECT id FROM dbo.breeds WHERE name = @breed", conn);
                        breedCmd.Parameters.AddWithValue("@breed", GetJsonProperty(data, "breed"));
                        var breedId = breedCmd.ExecuteScalar();

                        if (breedId == null)
                            return JsonSerializer.Serialize(new { error = "Breed not found" });

                        // Insert cattle record
                        SqlCommand insertCmd = new SqlCommand(
                            @"INSERT INTO dbo.cattle_records (tag, breed_id, weight, health, status, inspected_date)
                              VALUES (@tag, @breedId, @weight, @health, @status, @inspected)", conn);

                        insertCmd.Parameters.AddWithValue("@tag", GetJsonProperty(data, "tag"));
                        insertCmd.Parameters.AddWithValue("@breedId", breedId);
                        insertCmd.Parameters.AddWithValue("@weight", GetJsonProperty(data, "weight"));
                        insertCmd.Parameters.AddWithValue("@health", GetJsonProperty(data, "health"));
                        insertCmd.Parameters.AddWithValue("@status", GetJsonProperty(data, "status") ?? "Đã ghi nhận");
                        insertCmd.Parameters.AddWithValue("@inspected", GetJsonProperty(data, "inspected") ?? DateTime.Now.ToString("dd/MM/yyyy"));

                        insertCmd.ExecuteNonQuery();
                        return JsonSerializer.Serialize(new { success = true, tag = GetJsonProperty(data, "tag") });
                    }
                }
            }
            catch (Exception ex)
            {
                return JsonSerializer.Serialize(new { error = ex.Message });
            }
        }

        private static string GetBreeds()
        {
            try
            {
                using (SqlConnection conn = new SqlConnection(connectionString))
                {
                    conn.Open();
                    SqlCommand cmd = new SqlCommand(
                        @"SELECT b.id, b.name, b.subtitle, bc.quantity
                          FROM dbo.breeds b
                          LEFT JOIN dbo.breed_counts bc ON b.id = bc.breed_id", conn);

                    List<object> breeds = new List<object>();
                    using (SqlDataReader reader = cmd.ExecuteReader())
                    {
                        while (reader.Read())
                        {
                            breeds.Add(new
                            {
                                id = reader["id"],
                                name = reader["name"].ToString(),
                                subtitle = reader["subtitle"].ToString(),
                                quantity = reader["quantity"] as int?
                            });
                        }
                    }
                    return JsonSerializer.Serialize(breeds);
                }
            }
            catch (Exception ex)
            {
                return JsonSerializer.Serialize(new { error = ex.Message });
            }
        }

        private static string GetOrders()
        {
            try
            {
                using (SqlConnection conn = new SqlConnection(connectionString))
                {
                    conn.Open();
                    SqlCommand cmd = new SqlCommand("SELECT * FROM dbo.orders ORDER BY id DESC", conn);

                    List<object> orders = new List<object>();
                    using (SqlDataReader reader = cmd.ExecuteReader())
                    {
                        while (reader.Read())
                        {
                            orders.Add(new
                            {
                                id = reader["id"].ToString(),
                                customer = reader["customer"].ToString(),
                                status = reader["status"].ToString(),
                                amount = reader["amount"],
                                breed_required = reader["breed_required"].ToString(),
                                estimated_delivery_date = reader["estimated_delivery_date"].ToString(),
                                note = reader["note"].ToString()
                            });
                        }
                    }
                    return JsonSerializer.Serialize(orders);
                }
            }
            catch (Exception ex)
            {
                return JsonSerializer.Serialize(new { error = ex.Message });
            }
        }

        private static string AddOrder(HttpListenerContext context)
        {
            try
            {
                using (StreamReader reader = new StreamReader(context.Request.InputStream))
                {
                    string body = reader.ReadToEnd();
                    var options = new JsonSerializerOptions { PropertyNameCaseInsensitive = true };
                    var data = JsonSerializer.Deserialize<dynamic>(body, options);

                    using (SqlConnection conn = new SqlConnection(connectionString))
                    {
                        conn.Open();

                        // Get next order ID
                        string newId = GenerateOrderId(conn);

                        SqlCommand insertCmd = new SqlCommand(
                            @"INSERT INTO dbo.orders (id, customer, status, amount, breed_required, note, proposed_by_staff)
                              VALUES (@id, @customer, @status, @amount, @breedRequired, @note, 0)", conn);

                        insertCmd.Parameters.AddWithValue("@id", newId);
                        insertCmd.Parameters.AddWithValue("@customer", GetJsonProperty(data, "customer"));
                        insertCmd.Parameters.AddWithValue("@status", GetJsonProperty(data, "status") ?? "Đang xử lý");
                        insertCmd.Parameters.AddWithValue("@amount", long.Parse(GetJsonProperty(data, "amount").ToString()));
                        insertCmd.Parameters.AddWithValue("@breedRequired", GetJsonProperty(data, "breedRequired") ?? "");
                        insertCmd.Parameters.AddWithValue("@note", GetJsonProperty(data, "note") ?? "");

                        insertCmd.ExecuteNonQuery();
                        return JsonSerializer.Serialize(new { success = true, id = newId });
                    }
                }
            }
            catch (Exception ex)
            {
                return JsonSerializer.Serialize(new { error = ex.Message });
            }
        }

        private static string GetVaccineSchedules()
        {
            try
            {
                using (SqlConnection conn = new SqlConnection(connectionString))
                {
                    conn.Open();
                    SqlCommand cmd = new SqlCommand("SELECT * FROM dbo.vaccine_schedules ORDER BY id DESC", conn);

                    List<object> schedules = new List<object>();
                    using (SqlDataReader reader = cmd.ExecuteReader())
                    {
                        while (reader.Read())
                        {
                            schedules.Add(new
                            {
                                id = reader["id"].ToString(),
                                cattle_tag = reader["cattle_tag"].ToString(),
                                vaccine_name = reader["vaccine_name"].ToString(),
                                vaccination_date = reader["vaccination_date"].ToString(),
                                next_due_date = reader["next_due_date"].ToString(),
                                status = reader["status"].ToString()
                            });
                        }
                    }
                    return JsonSerializer.Serialize(schedules);
                }
            }
            catch (Exception ex)
            {
                return JsonSerializer.Serialize(new { error = ex.Message });
            }
        }

        private static string GetPartners()
        {
            try
            {
                using (SqlConnection conn = new SqlConnection(connectionString))
                {
                    conn.Open();
                    SqlCommand cmd = new SqlCommand("SELECT * FROM dbo.partners ORDER BY id DESC", conn);

                    List<object> partners = new List<object>();
                    using (SqlDataReader reader = cmd.ExecuteReader())
                    {
                        while (reader.Read())
                        {
                            partners.Add(new
                            {
                                id = reader["id"].ToString(),
                                name = reader["name"].ToString(),
                                type = reader["type"].ToString(),
                                contact = reader["contact"].ToString(),
                                created_date = reader["created_date"].ToString()
                            });
                        }
                    }
                    return JsonSerializer.Serialize(partners);
                }
            }
            catch (Exception ex)
            {
                return JsonSerializer.Serialize(new { error = ex.Message });
            }
        }

        private static object ExecuteScalar(SqlConnection conn, string query)
        {
            SqlCommand cmd = new SqlCommand(query, conn);
            return cmd.ExecuteScalar();
        }

        private static string GenerateOrderId(SqlConnection conn)
        {
            SqlCommand cmd = new SqlCommand(
                @"SELECT ISNULL(MAX(CAST(SUBSTRING(id, 4, 3) AS INT)), 900) FROM dbo.orders WHERE id LIKE 'DH-%'", conn);
            int maxNum = (int)cmd.ExecuteScalar();
            return $"DH-{(maxNum + 1).ToString().PadLeft(3, '0')}";
        }

        private static object GetJsonProperty(dynamic obj, string key)
        {
            try
            {
                var element = ((JsonElement)obj).GetProperty(key);
                return element.GetString() ?? element.GetRawText();
            }
            catch
            {
                return null;
            }
        }
    }
}
