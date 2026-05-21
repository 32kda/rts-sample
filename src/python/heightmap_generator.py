import numpy as np
from PIL import Image
import noise
from scipy.ndimage import gaussian_filter
import random

def generate_heightmap(width=1024, height=1024, scale=200.0, octaves=6, persistence=0.5, lacunarity=2.0):
    """
    Generate a heightmap with flat levels and varied slopes for RTS maps.
    """
    print("Generating base terrain...")
    
    # Create base Perlin noise
    world = np.zeros((height, width))
    for y in range(height):
        for x in range(width):
            # Generate noise value between -1 and 1
            nx = x / scale
            ny = y / scale
            value = noise.pnoise2(nx, ny, octaves=octaves, 
                                   persistence=persistence, 
                                   lacunarity=lacunarity, 
                                   repeatx=width, 
                                   repeaty=height, 
                                   base=random.randint(0, 1000))
            world[y][x] = value
    
    # Normalize to [0, 1] range
    world = (world - np.min(world)) / (np.max(world) - np.min(world))
    
    # Apply Gaussian blur for smoother transitions
    world = gaussian_filter(world, sigma=2)
    
    # Create a more balanced distribution by stretching the values
    # This ensures we have points in all ranges
    world = np.power(world, 0.8)  # Slight gamma adjustment for better distribution
    
    # Define level thresholds based on actual data distribution
    # Level 0: Low terrain (0-25%)
    # Level 1: Medium terrain (25-50%)
    # Level 2: High terrain (50-75%)
    # Level 3: Mountains (75-100%)
    
    heightmap = np.zeros_like(world)
    
    # Assign base flat areas with randomized selection for variety
    for y in range(height):
        for x in range(width):
            val = world[y][x]
            
            # Create flat plateaus with controlled spacing
            if val < 0.25:
                # Level 0: Lowlands
                heightmap[y][x] = 0.15  # Flat low terrain
            elif val < 0.5:
                # Level 1: Midlands
                heightmap[y][x] = 0.4   # Flat mid terrain
            elif val < 0.75:
                # Level 2: Highlands
                heightmap[y][x] = 0.65  # Flat high terrain
            else:
                # Level 3: Mountains
                heightmap[y][x] = 0.85  # Mountain base
    
    # Create transition zones (slopes) at level boundaries
    for y in range(height):
        for x in range(width):
            val = world[y][x]
            
            # Create slopes at boundaries (20% of the time)
            boundary_proximity = abs(val - 0.25) < 0.05 or abs(val - 0.5) < 0.05 or abs(val - 0.75) < 0.05
            
            if boundary_proximity and random.random() < 0.3:
                # Create a slope zone
                if 0.20 < val < 0.30:  # Between level 0 and 1
                    t = (val - 0.20) / 0.10
                    heightmap[y][x] = 0.15 * (1 - t) + 0.4 * t
                elif 0.45 < val < 0.55:  # Between level 1 and 2
                    t = (val - 0.45) / 0.10
                    heightmap[y][x] = 0.4 * (1 - t) + 0.65 * t
                elif 0.70 < val < 0.80:  # Between level 2 and 3
                    t = (val - 0.70) / 0.10
                    heightmap[y][x] = 0.65 * (1 - t) + 0.85 * t
    
    # Add random hills (gentle slopes 10-20 degrees)
    hills = generate_gentle_hills(width, height, world)
    heightmap = heightmap + hills
    
    # Add rocky cliffs (steep 70-90 degrees)
    cliffs = generate_rocky_cliffs(width, height, world)
    heightmap = np.maximum(heightmap, cliffs)
    
    # Add some random variation to break up perfect flatness
    variation = np.random.normal(0, 0.02, (height, width))
    heightmap = heightmap + variation
    
    # Clamp values to valid range
    heightmap = np.clip(heightmap, 0.0, 1.0)
    
    # Slight smoothing to blend features
    heightmap = gaussian_filter(heightmap, sigma=0.5)
    
    # Normalize to 16-bit range (0-65535)
    heightmap_16bit = (heightmap * 65535).astype(np.uint16)
    
    return heightmap_16bit

def generate_gentle_hills(width, height, world_base):
    """
    Generate smooth hills (10-20 degrees inclination) on flat levels
    """
    hills = np.zeros((height, width))
    
    # More hills distributed across all levels
    num_hills = random.randint(150, 250)
    
    for _ in range(num_hills):
        # Random hill center
        cx = random.randint(0, width - 1)
        cy = random.randint(0, height - 1)
        
        # Hill parameters
        hill_radius = random.randint(30, 100)
        hill_height = random.uniform(0.05, 0.12)
        
        # Calculate inclination angle (approx 10-20 degrees)
        # height/radius = tan(angle)
        angle_degrees = random.uniform(10, 20)
        hill_steepness = np.tan(np.radians(angle_degrees))
        
        # Create hill
        for y in range(max(0, cy - hill_radius), min(height, cy + hill_radius)):
            for x in range(max(0, cx - hill_radius), min(width, cx + hill_radius)):
                dx = x - cx
                dy = y - cy
                distance = np.sqrt(dx*dx + dy*dy)
                
                if distance < hill_radius:
                    # Smooth parabolic hill shape
                    t = 1.0 - (distance / hill_radius)
                    hill_value = (1.0 - (1.0 - t)**2) * hill_height
                    
                    # Add hill on any terrain type
                    hills[y][x] = max(hills[y][x], hill_value)
    
    return hills

def generate_rocky_cliffs(width, height, world_base):
    """
    Generate localized steep cliffs (70-90 degrees inclination)
    """
    cliffs = np.zeros((height, width))
    
    # Number of cliff features
    num_cliffs = random.randint(15, 30)
    
    for _ in range(num_cliffs):
        # Random cliff center (prefer higher elevations)
        cx = random.randint(0, width - 1)
        cy = random.randint(0, height - 1)
        
        # Cliff parameters
        cliff_radius = random.randint(20, 60)
        angle_degrees = random.uniform(70, 90)
        cliff_steepness = np.tan(np.radians(angle_degrees))
        
        # Create cliff area
        for y in range(max(0, cy - cliff_radius), min(height, cy + cliff_radius)):
            for x in range(max(0, cx - cliff_radius), min(width, cx + cliff_radius)):
                dx = x - cx
                dy = y - cy
                distance = np.sqrt(dx*dx + dy*dy)
                
                if distance < cliff_radius:
                    # Very steep radial gradient
                    t = 1.0 - (distance / cliff_radius)
                    # Exponential curve for steepness
                    cliff_value = np.power(t, 1.0 / (cliff_steepness * 0.5))
                    cliff_value = cliff_value * 0.3  # Limit cliff height
                    
                    # Add cliffs more often on higher elevation areas
                    if world_base[y][x] > 0.4:
                        cliffs[y][x] = max(cliffs[y][x], cliff_value)
    
    return cliffs

def add_rivers_and_erosion(heightmap_16bit):
    """
    Optional: Add simple river-like erosion patterns
    """
    heightmap = heightmap_16bit / 65535.0
    
    # Create meandering river paths
    rivers = np.zeros_like(heightmap)
    num_rivers = random.randint(3, 8)
    
    for _ in range(num_rivers):
        # Start at high elevation
        possible_starts = np.argwhere(heightmap > 0.7)
        if len(possible_starts) > 0:
            start = possible_starts[random.randint(0, len(possible_starts)-1)]
            y, x = start
            
            # Simple river path (random walk downhill)
            for step in range(200):
                if 0 <= y < heightmap.shape[0] and 0 <= x < heightmap.shape[1]:
                    rivers[y, x] = 1.0
                    
                    # Move downhill
                    neighbors = [
                        (y-1, x), (y+1, x), (y, x-1), (y, x+1),
                        (y-1, x-1), (y-1, x+1), (y+1, x-1), (y+1, x+1)
                    ]
                    valid_neighbors = [(ny, nx) for ny, nx in neighbors 
                                     if 0 <= ny < heightmap.shape[0] and 0 <= nx < heightmap.shape[1]]
                    
                    if valid_neighbors:
                        # Find lowest neighbor
                        lowest = min(valid_neighbors, key=lambda pos: heightmap[pos[0], pos[1]])
                        if heightmap[lowest[0], lowest[1]] < heightmap[y, x]:
                            y, x = lowest
                        else:
                            break
                    else:
                        break
    
    # Erode rivers into the terrain
    heightmap = heightmap - rivers * 0.05
    heightmap = np.clip(heightmap, 0.0, 1.0)
    
    return (heightmap * 65535).astype(np.uint16)

def visualize_metadata(heightmap_16bit, filename="heightmap_metadata.txt"):
    """
    Print and save metadata about the generated heightmap
    """
    heightmap_normalized = heightmap_16bit / 65535.0
    
    # Calculate slope statistics
    gy, gx = np.gradient(heightmap_normalized)
    slope = np.sqrt(gx**2 + gy**2)
    slope_degrees = np.arctan(slope * 10) * (180 / np.pi)
    
    # Calculate histogram for value distribution
    hist, bin_edges = np.histogram(heightmap_normalized, bins=20)
    
    metadata = f"""
Heightmap Generation Report
===========================
Dimensions: {heightmap_16bit.shape[1]}x{heightmap_16bit.shape[0]}
Bit depth: 16-bit PNG

Height Statistics:
----------------
Min height (0-65535): {np.min(heightmap_16bit)}
Max height: {np.max(heightmap_16bit)}
Mean height: {np.mean(heightmap_16bit):.1f}
Std deviation: {np.std(heightmap_16bit):.1f}

Normalized height (0-1):
----------------------
Min: {np.min(heightmap_normalized):.3f}
Max: {np.max(heightmap_normalized):.3f}
Mean: {np.mean(heightmap_normalized):.3f}
Std: {np.std(heightmap_normalized):.3f}

Slope Statistics (degrees):
-------------------------
Mean slope: {np.mean(slope_degrees):.1f}°
Max slope: {np.max(slope_degrees):.1f}°
Gentle slopes (10-30°): {np.sum((slope_degrees > 10) & (slope_degrees <= 30))} pixels ({np.sum((slope_degrees > 10) & (slope_degrees <= 30))/slope_degrees.size*100:.1f}%)
Steep slopes (30-60°): {np.sum((slope_degrees > 30) & (slope_degrees <= 60))} pixels ({np.sum((slope_degrees > 30) & (slope_degrees <= 60))/slope_degrees.size*100:.1f}%)
Cliffs (>60°): {np.sum(slope_degrees > 60)} pixels ({np.sum(slope_degrees > 60)/slope_degrees.size*100:.1f}%)

Terrain Composition (by normalized height):
------------------------------------------
Level 0 (Low, 0.0-0.25): {np.sum(heightmap_normalized < 0.25)} pixels ({np.sum(heightmap_normalized < 0.25)/heightmap_normalized.size*100:.1f}%)
Level 1 (Mid-low, 0.25-0.45): {np.sum((heightmap_normalized >= 0.25) & (heightmap_normalized < 0.45))} pixels ({(np.sum((heightmap_normalized >= 0.25) & (heightmap_normalized < 0.45))/heightmap_normalized.size*100):.1f}%)
Level 2 (Mid-high, 0.45-0.65): {np.sum((heightmap_normalized >= 0.45) & (heightmap_normalized < 0.65))} pixels ({(np.sum((heightmap_normalized >= 0.45) & (heightmap_normalized < 0.65))/heightmap_normalized.size*100):.1f}%)
Level 3 (High, 0.65-0.85): {np.sum((heightmap_normalized >= 0.65) & (heightmap_normalized < 0.85))} pixels ({(np.sum((heightmap_normalized >= 0.65) & (heightmap_normalized < 0.85))/heightmap_normalized.size*100):.1f}%)
Level 4 (Mountain, 0.85-1.0): {np.sum(heightmap_normalized >= 0.85)} pixels ({np.sum(heightmap_normalized >= 0.85)/heightmap_normalized.size*100:.1f}%)

Height Distribution Histogram (0-1 range, 20 bins):
--------------------------------------------------
"""
    
    for i in range(len(hist)):
        percent = hist[i] / heightmap_normalized.size * 100
        bar = '█' * int(percent / 2)
        metadata += f"{bin_edges[i]:.2f}-{bin_edges[i+1]:.2f}: {hist[i]:8d} pixels ({percent:5.1f}%) {bar}\n"
    
    print(metadata)
    
    with open(filename, 'w') as f:
        f.write(metadata)

def main():
    # Parameters - increased size for better distribution
    WIDTH = 2048
    HEIGHT = 2048
    
    print(f"Generating {WIDTH}x{HEIGHT} heightmap...")
    print("Creating balanced terrain with multiple levels...")
    
    # Generate heightmap
    heightmap = generate_heightmap(
        width=WIDTH,
        height=HEIGHT,
        scale=250.0,      # Adjusted scale
        octaves=5,        # Slightly fewer octaves for cleaner levels
        persistence=0.5,
        lacunarity=2.0
    )
    
    # Optional: Add rivers and erosion
    print("Adding erosion patterns...")
    heightmap = add_rivers_and_erosion(heightmap)
    
    # Save as 16-bit PNG
    output_filename = "rts_heightmap.png"
    img = Image.fromarray(heightmap, mode='I;16')
    img.save(output_filename)
    
    print(f"\nHeightmap saved as {output_filename}")
    
    # Generate and display metadata
    visualize_metadata(heightmap, "heightmap_metadata.txt")
    
    # Create visualizations
    # 8-bit preview
    preview = (heightmap / 256).astype(np.uint8)
    preview_img = Image.fromarray(preview, mode='L')
    preview_img.save("heightmap_preview.png")
    print("Preview image saved as heightmap_preview.png (8-bit)")
    
    # Create a colored preview for better visualization
    import matplotlib.pyplot as plt
    from matplotlib.colors import LinearSegmentedColormap
    
    fig, axes = plt.subplots(1, 2, figsize=(15, 6))
    
    # Grayscale preview
    axes[0].imshow(preview, cmap='gray', interpolation='nearest')
    axes[0].set_title('Heightmap Preview (Grayscale)')
    axes[0].axis('off')
    
    # Colored preview with terrain levels
    cmap = LinearSegmentedColormap.from_list('terrain', 
        ['darkblue', 'lightblue', 'green', 'lightgreen', 'yellow', 'brown', 'white'], 
        N=256)
    axes[1].imshow(heightmap / 65535.0, cmap=cmap, interpolation='nearest')
    axes[1].set_title('Heightmap Preview (Colored)')
    axes[1].axis('off')
    
    plt.tight_layout()
    plt.savefig('heightmap_colored_preview.png', dpi=150, bbox_inches='tight')
    plt.show()
    
    print("\nDone! Check the generated files:")
    print("  - rts_heightmap.png (16-bit heightmap for engine use)")
    print("  - heightmap_preview.png (8-bit grayscale preview)")
    print("  - heightmap_colored_preview.png (color-coded preview)")
    print("  - heightmap_metadata.txt (statistics report)")

if __name__ == "__main__":
    # Install required packages if not present:
    # pip install numpy pillow scipy noise matplotlib
    
    main()