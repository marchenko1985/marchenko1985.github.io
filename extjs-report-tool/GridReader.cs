using System;
using System.Collections.Generic;
using System.Linq;
using System.Text;
using System.Web;
using System.Data;
using System.Data.SqlClient;
using System.Text.RegularExpressions;
using RabotaUA.Model;
using System.IO;

namespace ExtJs
{
    public class GridReader
    {
        protected string connection_string = string.Empty;
        protected string procedure_name = string.Empty;
        protected string id_column_name = string.Empty;
        protected HttpContext context;
        protected DataSet ds;
        protected SqlDataAdapter da;
        protected SqlConnection con;
        protected SqlCommand cmd;

        protected int start = 0;
        protected int limit = 20;
        protected string sort = "";
        protected string dir = "ASC";

        public GridReader(string connection_string, string procedure_name, string id_column_name, HttpContext context)
        {
            this.connection_string = connection_string;
            this.procedure_name = procedure_name;
            this.id_column_name = id_column_name;
            this.sort = id_column_name;
            this.context = context;

            this.ds = new DataSet();
            this.con = new SqlConnection(this.connection_string);

            this.cmd = new SqlCommand(this.procedure_name, this.con);
            cmd.CommandType = CommandType.StoredProcedure;
            cmd.CommandTimeout = 900;

            this.da = new SqlDataAdapter(cmd);

            if (!string.IsNullOrEmpty(context.Request.Params["start"])) start = int.Parse(context.Request.Params["start"]);
            if (!string.IsNullOrEmpty(context.Request.Params["limit"])) limit = int.Parse(context.Request.Params["limit"]);

            if (!string.IsNullOrEmpty(context.Request.Params["sort"])) sort = context.Request.Params["sort"];
            if (!string.IsNullOrEmpty(context.Request.Params["dir"])) dir = context.Request.Params["dir"];

            FilterParams fp = new FilterParams(context.Request.Params["filter"]);

            con.Open();
            System.Data.SqlClient.SqlCommandBuilder.DeriveParameters(cmd);
            con.Close();

            foreach (System.Data.SqlClient.SqlParameter param in cmd.Parameters)
            {
                string name = param.ParameterName.ToString().Substring(1);
                if (name == "RETURN_VALUE") continue;

                if (name == "StartRowIndex")
                {
                    param.Value = start;
                    continue;
                }

                if (name == "MaximumRows")
                {
                    param.Value = limit;
                    continue;
                }

                if (name == "SortField")
                {
                    param.Value = sort;
                    continue;
                }

                if (name == "SortDirection")
                {
                    param.Value = dir;
                    continue;
                }

                string extJsType = ExtJs.TypeConverter.ToExtJsType(param.SqlDbType);
                if (extJsType == "number")
                {
                    if (name.EndsWith("To")) param.Value = fp.getNumericTo(Regex.Replace(name, "To$", ""));
                    else if (name.EndsWith("From")) param.Value = fp.getNumericFrom(Regex.Replace(name, "From$", ""));
                    else if (name.EndsWith("Equal")) param.Value = fp.getNumericEq(Regex.Replace(name, "Equal$", ""));
                }
                else if (extJsType == "bool") param.Value = fp.getBool(name);
                else if (extJsType == "string")
                {
                    string name2find = name;
                    if (name.EndsWith("s")) name2find = name2find.Substring(0, name2find.Length - 1);
                    param.Value = fp.getList(name2find);
                }
                else if (extJsType == "date")
                {
                    if (name.EndsWith("To")) param.Value = fp.getDateTo(Regex.Replace(name, "To$", ""));
                    else if (name.EndsWith("From")) param.Value = fp.getDateFrom(Regex.Replace(name, "From$", ""));
                    else if (name.EndsWith("Equal")) param.Value = fp.getDateEq(Regex.Replace(name, "Equal$", ""));
                }
            }
        }

        public string GetJson()
        {
            this.da.Fill(this.ds);

            var response = new
            {
                total = Convert.ToInt32(ds.Tables[1].Rows[0][0]),
                success = true,
                message = "ok",
                metaData = new ExtJs.MetaData(ds.Tables[0], this.id_column_name, this.sort, this.dir),
                data = ds.Tables[0]
            };

            return Newtonsoft.Json.JsonConvert.SerializeObject(response, Newtonsoft.Json.Formatting.Indented, new Newtonsoft.Json.Converters.JavaScriptDateTimeConverter());
        }

        public override string ToString()
        {
            if (this.context.Request.QueryString["excel"] == null)
            {
                return this.GetJson();
            }
            else
            {
                this.cmd.Parameters["@StartRowIndex"].Value = 0;
                this.cmd.Parameters["@MaximumRows"].Value = 100000;

                this.da.Fill(this.ds);

                this.context.Response.Clear();
                this.context.Response.ContentType = "application/ms-excel";
                this.context.Response.AddHeader("Content-Disposition", "attachment;filename=report.xls");

                ExcelHelper helper = new ExcelHelper();
                string file = helper.ProcessToExcel(this.ds.Tables[0]);
                this.context.Response.WriteFile(file);

                this.context.Response.Flush();

                try
                {
                    File.Delete(file);
                }
                catch { }

                return file;
            }
        }
    }
}
