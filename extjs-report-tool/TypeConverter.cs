using System;
using System.Collections.Generic;
using System.Linq;
using System.Text;
using System.Data;

namespace ExtJs
{
    public static class TypeConverter
    {
        private struct TypeMapEntry
        {
            public Type Type;
            public DbType DbType;
            public SqlDbType SqlDbType;
            public string ExtJsType;
            public TypeMapEntry(Type type, DbType dbType, SqlDbType sqlDbType, string extJsType)
            {
                this.Type = type;
                this.DbType = dbType;
                this.SqlDbType = sqlDbType;
                this.ExtJsType = extJsType;
            }
        };

        private static List<TypeMapEntry> _TypeList = new List<TypeMapEntry>();

        static TypeConverter()
        {
            _TypeList.Add(new TypeMapEntry(typeof(bool), DbType.Boolean, SqlDbType.Bit, "bool"));
            _TypeList.Add(new TypeMapEntry(typeof(byte), DbType.Double, SqlDbType.TinyInt, "number"));
            _TypeList.Add(new TypeMapEntry(typeof(DateTime), DbType.DateTime, SqlDbType.DateTime, "date"));
            _TypeList.Add(new TypeMapEntry(typeof(Decimal), DbType.Decimal, SqlDbType.Decimal, "number"));
            _TypeList.Add(new TypeMapEntry(typeof(double), DbType.Double, SqlDbType.Float, "number"));
            _TypeList.Add(new TypeMapEntry(typeof(Guid), DbType.Guid, SqlDbType.UniqueIdentifier, "string"));
            _TypeList.Add(new TypeMapEntry(typeof(Int16), DbType.Int16, SqlDbType.SmallInt, "number"));
            _TypeList.Add(new TypeMapEntry(typeof(Int32), DbType.Int32, SqlDbType.Int, "number"));
            _TypeList.Add(new TypeMapEntry(typeof(Int64), DbType.Int64, SqlDbType.BigInt, "number"));
            _TypeList.Add(new TypeMapEntry(typeof(string), DbType.String, SqlDbType.VarChar, "string"));
        }

        public static Type ToNetType(DbType dbType)
        {
            TypeMapEntry entry = Find(dbType);
            return entry.Type;
        }

        public static Type ToNetType(SqlDbType sqlDbType)
        {
            TypeMapEntry entry = Find(sqlDbType);
            return entry.Type;
        }

        public static Type ToNetType(string extJsType)
        {
            TypeMapEntry entry = Find(extJsType);
            return entry.Type;
        }

        public static DbType ToDbType(Type type)
        {
            TypeMapEntry entry = Find(type);
            return entry.DbType;
        }

        public static DbType ToDbType(SqlDbType sqlDbType)
        {
            TypeMapEntry entry = Find(sqlDbType);
            return entry.DbType;
        }

        public static DbType ToDbType(string extJsType)
        {
            TypeMapEntry entry = Find(extJsType);
            return entry.DbType;
        }

        public static SqlDbType ToSqlDbType(Type type)
        {
            TypeMapEntry entry = Find(type);
            return entry.SqlDbType;
        }

        public static SqlDbType ToSqlDbType(DbType dbType)
        {
            TypeMapEntry entry = Find(dbType);
            return entry.SqlDbType;
        }

        public static SqlDbType ToSqlDbType(string extJsType)
        {
            TypeMapEntry entry = Find(extJsType);
            return entry.SqlDbType;
        }

        public static string ToExtJsType(Type type)
        {
            TypeMapEntry entry = Find(type);
            return entry.ExtJsType;
        }

        public static string ToExtJsType(DbType dbType)
        {
            TypeMapEntry entry = Find(dbType);
            return entry.ExtJsType;
        }

        public static string ToExtJsType(SqlDbType sqlDbType)
        {
            TypeMapEntry entry = Find(sqlDbType);
            return entry.ExtJsType;
        }

        private static TypeMapEntry Find(Type type)
        {
            object retObj = null;
            for (int i = 0; i < _TypeList.Count; i++)
            {
                TypeMapEntry entry = _TypeList[i];
                if (entry.Type == type)
                {
                    retObj = entry;
                    break;
                }
            }
            if (retObj == null)
            {
                throw new ApplicationException("Referenced an unsupported Type");
            }
            return (TypeMapEntry)retObj;
        }

        private static TypeMapEntry Find(DbType dbType)
        {
            object retObj = null;
            for (int i = 0; i < _TypeList.Count; i++)
            {
                TypeMapEntry entry = (TypeMapEntry)_TypeList[i];
                if (entry.DbType == dbType)
                {
                    retObj = entry;
                    break;
                }
            }
            if (retObj == null)
            {
                throw new ApplicationException("Referenced an unsupported DbType");
            }
            return (TypeMapEntry)retObj;
        }

        private static TypeMapEntry Find(SqlDbType sqlDbType)
        {
            object retObj = null;
            for (int i = 0; i < _TypeList.Count; i++)
            {
                TypeMapEntry entry = (TypeMapEntry)_TypeList[i];
                if (entry.SqlDbType == sqlDbType)
                {
                    retObj = entry;
                    break;
                }
            }
            if (retObj == null)
            {
                throw new ApplicationException("Referenced an unsupported SqlDbType");
            }

            return (TypeMapEntry)retObj;
        }

        private static TypeMapEntry Find(string extJsType)
        {
            object retObj = null;
            for (int i = 0; i < _TypeList.Count; i++)
            {
                TypeMapEntry entry = (TypeMapEntry)_TypeList[i];
                if (entry.ExtJsType == extJsType)
                {
                    retObj = entry;
                    break;
                }
            }
            if (retObj == null)
            {
                throw new ApplicationException("Referenced an unsupported SqlDbType");
            }

            return (TypeMapEntry)retObj;
        }
    }
}
