using UnityEngine;
using UnityEngine.Rendering;

/// Builds a flat, finely subdivided square grid to use as the water surface.
/// The waves are made by the shader moving vertices on the GPU, so the grid needs
/// enough vertices to represent them (that is the point of Phase 1's subdivision lesson).
///
/// Add this to an empty GameObject. It adds a MeshFilter and MeshRenderer for you;
/// assign your water material to the MeshRenderer.
[ExecuteAlways]
[RequireComponent(typeof(MeshFilter), typeof(MeshRenderer))]
public class WaterGridMesh : MonoBehaviour
{
    [Tooltip("Quads along each side. Vertex count = (n + 1) squared.")]
    [Range(1, 500)] public int quadsPerSide = 200;

    [Tooltip("Side length in world units (before the object's scale).")]
    [Min(0.1f)] public float size = 50f;

    [Tooltip("The shader moves vertices on the GPU, and the CPU does not know about it. " +
             "Extra bounds stop the camera from culling the surface by mistake.")]
    [Min(0f)] public float boundsPadding = 20f;

    Mesh mesh;

    void OnEnable()  { Build(); }
    void OnDisable() { DestroyMesh(); }

#if UNITY_EDITOR
    // Rebuild when you change values in the Inspector. Doing it one editor tick later
    // avoids Unity's warnings about creating objects inside OnValidate.
    void OnValidate()
    {
        UnityEditor.EditorApplication.delayCall += () =>
        {
            if (this != null && isActiveAndEnabled) Build();
        };
    }
#endif

    [ContextMenu("Rebuild Mesh")]
    public void Build()
    {
        DestroyMesh();

        int n = quadsPerSide;
        int row = n + 1;                       // vertices per row
        var vertices = new Vector3[row * row];
        var normals  = new Vector3[row * row];
        var uvs      = new Vector2[row * row];
        var indices  = new int[n * n * 6];

        float step = size / n;
        float half = size * 0.5f;

        for (int z = 0; z <= n; z++)
        {
            for (int x = 0; x <= n; x++)
            {
                int i = z * row + x;
                vertices[i] = new Vector3(x * step - half, 0f, z * step - half);
                normals[i]  = Vector3.up;
                uvs[i]      = new Vector2((float)x / n, (float)z / n);
            }
        }

        int t = 0;
        for (int z = 0; z < n; z++)
        {
            for (int x = 0; x < n; x++)
            {
                int i = z * row + x;

                // Two triangles per quad, clockwise seen from above (Unity's front-face winding).
                indices[t++] = i;
                indices[t++] = i + row;
                indices[t++] = i + 1;

                indices[t++] = i + 1;
                indices[t++] = i + row;
                indices[t++] = i + row + 1;
            }
        }

        mesh = new Mesh { name = "Water Grid" };
        mesh.indexFormat = IndexFormat.UInt32;   // allows more than 65,535 vertices
        mesh.vertices = vertices;
        mesh.normals = normals;
        mesh.uv = uvs;
        mesh.triangles = indices;
        mesh.bounds = new Bounds(Vector3.zero,
            new Vector3(size + boundsPadding, boundsPadding, size + boundsPadding));
        mesh.hideFlags = HideFlags.HideAndDontSave;   // rebuilt on load, never saved into the scene

        GetComponent<MeshFilter>().sharedMesh = mesh;
    }

    void DestroyMesh()
    {
        if (mesh == null) return;
        if (Application.isPlaying) Destroy(mesh); else DestroyImmediate(mesh);
        mesh = null;
    }
}